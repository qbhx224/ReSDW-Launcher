#!/usr/bin/env python3
"""
SMAPI Android 实机性能监测与 A/B 对照脚本
用法:
  1. 开始录制一段跑图（按 Ctrl+C 随时结束，或加 --duration 120 定时结束）:
     python scripts/smapi-perf-monitor.py record smapi-4.5.2.5
     python scripts/smapi-perf-monitor.py record smapi-4.5.2.6

  2. 对比两次测试结果:
     python scripts/smapi-perf-monitor.py compare smapi-4.5.2.5 smapi-4.5.2.6

  3. 查看已保存的测试记录:
     python scripts/smapi-perf-monitor.py list

提示: 如需测真实电池掉电与温升，建议先插线运行 `adb tcpip 5555` + `adb connect <手机Wi-Fi IP>:5555` 后拔掉 USB 再测。
"""
from __future__ import annotations

import argparse
import json
import pathlib
import re
import signal
import subprocess
import sys
import time
from datetime import datetime

PKG_GAME = "org.qbhx.resdwlauncher:game"
SMAPI_LOG = "/storage/emulated/0/Android/data/org.qbhx.resdwlauncher/files/ErrorLogs/SMAPI-latest.txt"
RESULTS_DIR = pathlib.Path(__file__).resolve().parent.parent / "analysis" / "perf-results"
STOP_FILE = RESULTS_DIR / ".stop"

TELEMETRY_RE = re.compile(
    r"\[FrameTelemetry\]\s+world\s+(?P<sec>[0-9.]+)s:\s+"
    r"fps=(?P<fps>[0-9.]+),\s+"
    r"upd=(?P<updAvg>[0-9.]+)/(?P<updMax>[0-9.]+)ms,\s+"
    r"draw=(?P<drawAvg>[0-9.]+)/(?P<drawMax>[0-9.]+)ms,\s+"
    r"gapMax=(?P<gapMax>[0-9.]+)ms,\s+"
    r">33ms=(?P<gt33>\d+),\s+"
    r">50ms=(?P<gt50>\d+),\s+"
    r"gc=(?P<gc0>\d+)/(?P<gc1>\d+)/(?P<gc2>\d+)"
)


def adb(serial: str | None, *args: str, check: bool = True) -> str:
    cmd = ["adb"]
    if serial:
        cmd.extend(["-s", serial])
    cmd.extend(args)
    r = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace")
    if check and r.returncode != 0:
        raise RuntimeError(f"adb {' '.join(args)} failed: {r.stderr.strip() or r.stdout.strip()}")
    return r.stdout


def get_game_pid(serial: str | None) -> str:
    out = adb(serial, "shell", f"pidof {PKG_GAME}", check=False).strip()
    return out.split()[0] if out else ""


def get_smapi_header_and_line_count(serial: str | None) -> tuple[str, int]:
    out = adb(
        serial,
        "shell",
        f"head -n 5 '{SMAPI_LOG}' 2>/dev/null; echo '---COUNT---'; wc -l < '{SMAPI_LOG}' 2>/dev/null || echo 0",
        check=False,
    )
    parts = out.split("---COUNT---", 1)
    header = ""
    for ln in parts[0].splitlines():
        if "SMAPI v" in ln:
            header = ln.strip()
            break
    count = 0
    if len(parts) > 1:
        s = parts[1].strip()
        if s.isdigit():
            count = int(s)
    return header, count


def read_new_log_lines(serial: str | None, start_line: int) -> list[str]:
    out = adb(
        serial,
        "shell",
        f"tail -n +{max(1, start_line + 1)} '{SMAPI_LOG}' 2>/dev/null",
        check=False,
    )
    return out.splitlines()


def sample_device_once(serial: str | None, pid: str, page_bytes: int) -> dict:
    # Single adb round-trip for /proc/<pid>/statm + /proc/<pid>/task/*/stat + dumpsys battery
    cmd = (
        f"cat /proc/{pid}/statm 2>/dev/null; echo '===BAT==='; "
        f"dumpsys battery 2>/dev/null; echo '===THREADS==='; "
        f"for f in /proc/{pid}/task/*/stat; do [ -r \"$f\" ] && cat \"$f\"; done"
    )
    out = adb(serial, "shell", cmd, check=False)
    sec_statm, _, rest = out.partition("===BAT===")
    sec_bat, _, sec_threads = rest.partition("===THREADS===")

    # RSS
    rss_mb = -1.0
    statm_parts = sec_statm.strip().split()
    if len(statm_parts) >= 2 and statm_parts[1].isdigit():
        rss_mb = round(int(statm_parts[1]) * page_bytes / (1024 * 1024), 1)

    # Battery
    bat: dict[str, str] = {}
    for key in ["USB powered", "AC powered", "Wireless powered", "Charge counter", "level", "temperature", "status"]:
        m = re.search(rf"{re.escape(key)}:\s*(\S+)", sec_bat)
        if m:
            bat[key] = m.group(1)

    temp_c = round(int(bat["temperature"]) / 10.0, 1) if bat.get("temperature", "").lstrip("-").isdigit() else None
    charge_uah = int(bat["Charge counter"]) if bat.get("Charge counter", "").lstrip("-").isdigit() else None
    level = int(bat["level"]) if bat.get("level", "").isdigit() else None
    charging = any(bat.get(k) == "true" for k in ("USB powered", "AC powered", "Wireless powered"))

    # Threads
    threads: dict[int, tuple[str, int]] = {}
    for line in sec_threads.splitlines():
        lp = line.find("(")
        rp = line.rfind(")")
        if lp < 0 or rp < 0:
            continue
        tid_str = line[:lp].strip()
        if not tid_str.isdigit():
            continue
        tid = int(tid_str)
        comm = line[lp + 1 : rp]
        fields = line[rp + 2 :].split()
        if len(fields) >= 13 and fields[11].isdigit() and fields[12].isdigit():
            ticks = int(fields[11]) + int(fields[12])
            threads[tid] = (comm, ticks)

    return {
        "ts": time.monotonic(),
        "rssMb": rss_mb,
        "tempC": temp_c,
        "chargeUah": charge_uah,
        "level": level,
        "charging": charging,
        "threads": threads,
    }


def parse_telemetry(lines: list[str]) -> list[dict]:
    items = []
    for ln in lines:
        m = TELEMETRY_RE.search(ln)
        if m:
            items.append(
                {
                    "sec": float(m.group("sec")),
                    "fps": float(m.group("fps")),
                    "updAvgMs": float(m.group("updAvg")),
                    "updMaxMs": float(m.group("updMax")),
                    "drawAvgMs": float(m.group("drawAvg")),
                    "drawMaxMs": float(m.group("drawMax")),
                    "gapMaxMs": float(m.group("gapMax")),
                    "gapsOver33Ms": int(m.group("gt33")),
                    "gapsOver50Ms": int(m.group("gt50")),
                    "gc0": int(m.group("gc0")),
                    "gc1": int(m.group("gc1")),
                    "gc2": int(m.group("gc2")),
                    "raw": ln.strip(),
                }
            )
    return items


def cmd_record(args: argparse.Namespace) -> None:
    serial = args.serial
    label = args.label
    interval = max(1.0, float(args.interval))
    duration = float(args.duration) if args.duration else None

    RESULTS_DIR.mkdir(parents=True, exist_ok=True)
    if STOP_FILE.exists():
        STOP_FILE.unlink()

    print(f"等待游戏进程 ({PKG_GAME}) 启动（请点击「开始游戏」）...", flush=True)
    pid = ""
    while not pid:
        if STOP_FILE.exists():
            print("收到停止信号，退出等待。", flush=True)
            return
        pid = get_game_pid(serial)
        if not pid:
            time.sleep(0.4)

    t_pid_seen = time.monotonic()
    smapi_header, start_log_line = get_smapi_header_and_line_count(serial)
    psize = adb(serial, "shell", "getconf PAGESIZE", check=False).strip()
    page_bytes = int(psize) if psize.isdigit() else 4096
    clktck = adb(serial, "shell", "getconf CLK_TCK", check=False).strip()
    clk_tck = int(clktck) if clktck.isdigit() else 100

    print("============================================================", flush=True)
    print(f"开始监测 [{label}] | PID={pid}", flush=True)
    if smapi_header:
        print(f"SMAPI: {smapi_header}", flush=True)
    if duration:
        print(f"模式: 定时 {duration:.0f}s（间隔 {interval:.0f}s），也可随时按 Ctrl+C 提前结束并保存", flush=True)
    else:
        print(f"模式: 手动控制（间隔 {interval:.0f}s），跑完路线后按 Ctrl+C 结束并保存", flush=True)
    print("============================================================", flush=True)

    stop_requested = False

    def handle_sigint(_signum, _frame):
        nonlocal stop_requested
        stop_requested = True

    signal.signal(signal.SIGINT, handle_sigint)

    first = sample_device_once(serial, pid, page_bytes)
    prev = first
    t_start = first["ts"]

    if first["charging"]:
        print("[提示] 当前设备处于 USB/充电状态，电量与温升数据会受充电影响（CPU/FPS/RSS 仍准确）。")

    samples = []
    try:
        while not stop_requested:
            time.sleep(interval)
            if stop_requested or STOP_FILE.exists():
                break

            cur_pid = get_game_pid(serial)
            if cur_pid != pid:
                print("\n[警告] 游戏进程已退出或重启，自动结束采样。", flush=True)
                break

            if not smapi_header:
                hdr, _ = get_smapi_header_and_line_count(serial)
                if hdr:
                    smapi_header = hdr
                    print(f"[SMAPI] {smapi_header}", flush=True)

            cur = sample_device_once(serial, pid, page_bytes)
            dt_sec = max(0.05, cur["ts"] - prev["ts"])

            step_ticks = 0
            top_name = "-"
            top_cpu = 0.0
            for tid, (comm, t1) in cur["threads"].items():
                t0 = prev["threads"][tid][1] if tid in prev["threads"] else 0
                d = max(0, t1 - t0)
                step_ticks += d
                c = (d / clk_tck) / dt_sec * 100.0
                if c > top_cpu:
                    top_cpu = c
                    top_name = comm

            step_cpu = round((step_ticks / clk_tck) / dt_sec * 100.0, 1)
            elapsed = cur["ts"] - t_start
            samples.append(
                {
                    "elapsedSec": round(elapsed, 1),
                    "totalCpuPercent": step_cpu,
                    "topThread": top_name,
                    "topThreadCpuPercent": round(top_cpu, 1),
                    "rssMb": cur["rssMb"],
                    "tempC": cur["tempC"],
                    "chargeUah": cur["chargeUah"],
                    "level": cur["level"],
                    "threadCount": len(cur["threads"]),
                }
            )

            mm, ss = divmod(int(elapsed), 60)
            chg_str = f"{cur['chargeUah']/1000:.0f}mAh" if cur["chargeUah"] is not None else "--"
            temp_str = f"{cur['tempC']:.1f}C" if cur["tempC"] is not None else "--"
            print(
                f"[{mm:02d}:{ss:02d}] CPU={step_cpu:5.1f}% "
                f"(top: {top_name:<15} {top_cpu:4.1f}%) | "
                f"RSS={cur['rssMb']:6.1f}MB | Temp={temp_str} | Batt={cur['level']}% ({chg_str})"
            )

            prev = cur
            if duration and elapsed >= duration:
                break
    except KeyboardInterrupt:
        pass

    total_elapsed = max(0.1, prev["ts"] - first["ts"])

    # Exact whole-window per-thread CPU average from first -> prev
    thread_totals = []
    whole_ticks = 0
    for tid, (comm, t1) in prev["threads"].items():
        t0 = first["threads"][tid][1] if tid in first["threads"] else 0
        d = max(0, t1 - t0)
        whole_ticks += d
        thread_totals.append(
            {
                "tid": tid,
                "comm": comm,
                "avgCpuPercent": round((d / clk_tck) / total_elapsed * 100.0, 1),
                "ticks": d,
            }
        )
    thread_totals.sort(key=lambda x: x["avgCpuPercent"], reverse=True)
    whole_avg_cpu = round((whole_ticks / clk_tck) / total_elapsed * 100.0, 1)

    # Refresh latest SMAPI header & read all new log lines
    latest_hdr, _ = get_smapi_header_and_line_count(serial)
    if latest_hdr:
        smapi_header = latest_hdr
    # If game just launched from cold, read from line 0 so all startup + telemetry lines are captured
    all_lines = read_new_log_lines(serial, 0 if start_log_line > 50 else start_log_line)
    # Wait: if the log was recreated after start_log_line, tail from line 0 automatically
    new_lines = read_new_log_lines(serial, start_log_line)
    if not new_lines and all_lines:
        new_lines = all_lines
    telemetry = parse_telemetry(new_lines)
    errors = [l for l in new_lines if " ERROR " in l]
    warns = [l for l in new_lines if " WARN " in l]
    alerts = [l for l in new_lines if " ALERT " in l]

    # Telemetry aggregate
    telem_summary = None
    if telemetry:
        total_w = sum(t["sec"] for t in telemetry) or 1.0
        telem_summary = {
            "windowCount": len(telemetry),
            "avgFps": round(sum(t["fps"] * t["sec"] for t in telemetry) / total_w, 1),
            "avgUpdMs": round(sum(t["updAvgMs"] * t["sec"] for t in telemetry) / total_w, 2),
            "maxUpdMs": round(max(t["updMaxMs"] for t in telemetry), 1),
            "avgDrawMs": round(sum(t["drawAvgMs"] * t["sec"] for t in telemetry) / total_w, 2),
            "maxDrawMs": round(max(t["drawMaxMs"] for t in telemetry), 1),
            "maxGapMs": round(max(t["gapMaxMs"] for t in telemetry), 1),
            "totalGapsOver33Ms": sum(t["gapsOver33Ms"] for t in telemetry),
            "totalGapsOver50Ms": sum(t["gapsOver50Ms"] for t in telemetry),
            "totalGc0": sum(t["gc0"] for t in telemetry),
            "totalGc1": sum(t["gc1"] for t in telemetry),
            "totalGc2": sum(t["gc2"] for t in telemetry),
        }

    rss_vals = [s["rssMb"] for s in samples if s["rssMb"] > 0] or [first["rssMb"]]
    cpu_vals = [s["totalCpuPercent"] for s in samples] or [whole_avg_cpu]

    charge_delta_mah = None
    avg_current_ma = None
    if first["chargeUah"] is not None and prev["chargeUah"] is not None:
        charge_delta_mah = round((first["chargeUah"] - prev["chargeUah"]) / 1000.0, 2)
        if not first["charging"] and not prev["charging"] and total_elapsed >= 10:
            avg_current_ma = round(charge_delta_mah / (total_elapsed / 3600.0), 1)

    temp_delta_c = None
    if first["tempC"] is not None and prev["tempC"] is not None:
        temp_delta_c = round(prev["tempC"] - first["tempC"], 1)

    report = {
        "label": label,
        "recordedAt": datetime.now().strftime("%Y-%m-%d %H:%M:%S"),
        "pid": pid,
        "smapiHeader": smapi_header,
        "durationSec": round(total_elapsed, 1),
        "sampleCount": len(samples),
        "charging": first["charging"] or prev["charging"],
        "cpu": {
            "avgTotalPercent": whole_avg_cpu,
            "peakTotalPercent": round(max(cpu_vals), 1),
            "topThreads": thread_totals[:10],
        },
        "memory": {
            "startRssMb": first["rssMb"],
            "avgRssMb": round(sum(rss_vals) / len(rss_vals), 1),
            "peakRssMb": round(max(rss_vals), 1),
            "endRssMb": prev["rssMb"],
        },
        "battery": {
            "startLevel": first["level"],
            "endLevel": prev["level"],
            "startTempC": first["tempC"],
            "endTempC": prev["tempC"],
            "tempDeltaC": temp_delta_c,
            "startChargeUah": first["chargeUah"],
            "endChargeUah": prev["chargeUah"],
            "dischargeMah": charge_delta_mah,
            "avgDischargeMa": avg_current_ma,
        },
        "frameTelemetry": telem_summary,
        "frameTelemetryWindows": telemetry,
        "logs": {
            "newLines": len(new_lines),
            "errors": len(errors),
            "warns": len(warns),
            "alerts": len(alerts),
        },
        "samples": samples,
    }

    RESULTS_DIR.mkdir(parents=True, exist_ok=True)
    out_path = RESULTS_DIR / f"{label}.json"
    out_path.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    print("\n============================================================")
    print(f"已保存监测结果: {out_path}")
    print(
        f"汇总: 时长={report['durationSec']}s | 平均总CPU={whole_avg_cpu}% (峰值 {report['cpu']['peakTotalPercent']}%) | "
        f"RSS={report['memory']['avgRssMb']}MB (峰值 {report['memory']['peakRssMb']}MB)"
    )
    if temp_delta_c is not None:
        print(f"温度: {first['tempC']}°C -> {prev['tempC']}°C (变化 {temp_delta_c:+.1f}°C)")
    if avg_current_ma is not None:
        print(f"耗电: {charge_delta_mah:.1f} mAh (平均电流 {avg_current_ma:.0f} mA)")
    if telem_summary:
        print(
            f"帧率(SMAPI遥测 {telem_summary['windowCount']}段): FPS={telem_summary['avgFps']} | "
            f"upd={telem_summary['avgUpdMs']}/{telem_summary['maxUpdMs']}ms | "
            f"draw={telem_summary['avgDrawMs']}/{telem_summary['maxDrawMs']}ms | "
            f">33ms={telem_summary['totalGapsOver33Ms']} | >50ms={telem_summary['totalGapsOver50Ms']} | "
            f"GC={telem_summary['totalGc0']}/{telem_summary['totalGc1']}/{telem_summary['totalGc2']}"
        )
    else:
        print("帧率(SMAPI遥测): 本段时长未跨过 30s 遥测窗口（建议进存档跑图 ≥ 35 秒以捕获完整帧率与卡顿统计）")
    print(f"日志: ERROR={len(errors)}, WARN={len(warns)}, ALERT={len(alerts)}")
    print("============================================================")


def resolve_result_path(name: str) -> pathlib.Path:
    p = pathlib.Path(name)
    if p.exists():
        return p
    cand = RESULTS_DIR / (name if name.endswith(".json") else f"{name}.json")
    if cand.exists():
        return cand
    raise SystemExit(f"找不到测试记录: {name}（目录: {RESULTS_DIR}）")


def fmt_delta(a: float | None, b: float | None, unit: str = "", lower_better: bool = True) -> str:
    if a is None or b is None:
        return "—"
    d = b - a
    pct = f" ({d / a * 100:+.1f}%)" if a != 0 else ""
    mark = ""
    if abs(d) > 1e-6:
        good = (d < 0) if lower_better else (d > 0)
        mark = " [优]" if good else " [差]"
    return f"{d:+.1f}{unit}{pct}{mark}"


def cmd_compare(args: argparse.Namespace) -> None:
    pa = resolve_result_path(args.a)
    pb = resolve_result_path(args.b)
    a = json.loads(pa.read_text(encoding="utf-8"))
    b = json.loads(pb.read_text(encoding="utf-8"))

    la, lb = a["label"], b["label"]
    print(f"\n=== SMAPI 跑图性能对比: {la} vs {lb} ===")
    print(f"A ({la}): {a.get('smapiHeader', '')}")
    print(f"B ({lb}): {b.get('smapiHeader', '')}\n")

    rows = [
        ("测试时长", f"{a['durationSec']}s", f"{b['durationSec']}s", "—"),
        (
            "平均总进程 CPU",
            f"{a['cpu']['avgTotalPercent']}%",
            f"{b['cpu']['avgTotalPercent']}%",
            fmt_delta(a["cpu"]["avgTotalPercent"], b["cpu"]["avgTotalPercent"], "%", lower_better=True),
        ),
        (
            "峰值总进程 CPU",
            f"{a['cpu']['peakTotalPercent']}%",
            f"{b['cpu']['peakTotalPercent']}%",
            fmt_delta(a["cpu"]["peakTotalPercent"], b["cpu"]["peakTotalPercent"], "%", lower_better=True),
        ),
        (
            "平均物理内存 RSS",
            f"{a['memory']['avgRssMb']} MB",
            f"{b['memory']['avgRssMb']} MB",
            fmt_delta(a["memory"]["avgRssMb"], b["memory"]["avgRssMb"], " MB", lower_better=True),
        ),
        (
            "峰值物理内存 RSS",
            f"{a['memory']['peakRssMb']} MB",
            f"{b['memory']['peakRssMb']} MB",
            fmt_delta(a["memory"]["peakRssMb"], b["memory"]["peakRssMb"], " MB", lower_better=True),
        ),
        (
            "电池温升 (始->终)",
            f"{a['battery']['startTempC']}->{a['battery']['endTempC']}°C ({a['battery']['tempDeltaC']:+.1f}°C)"
            if a["battery"]["tempDeltaC"] is not None
            else "—",
            f"{b['battery']['startTempC']}->{b['battery']['endTempC']}°C ({b['battery']['tempDeltaC']:+.1f}°C)"
            if b["battery"]["tempDeltaC"] is not None
            else "—",
            fmt_delta(a["battery"]["tempDeltaC"], b["battery"]["tempDeltaC"], "°C", lower_better=True),
        ),
        (
            "电池平均放电电流",
            f"{a['battery']['avgDischargeMa']} mA" if a["battery"]["avgDischargeMa"] is not None else ("充电中" if a["charging"] else "—"),
            f"{b['battery']['avgDischargeMa']} mA" if b["battery"]["avgDischargeMa"] is not None else ("充电中" if b["charging"] else "—"),
            fmt_delta(a["battery"]["avgDischargeMa"], b["battery"]["avgDischargeMa"], " mA", lower_better=True),
        ),
    ]

    ta, tb = a.get("frameTelemetry"), b.get("frameTelemetry")
    if ta or tb:
        rows.extend(
            [
                (
                    "平均 FPS (SMAPI遥测)",
                    f"{ta['avgFps']}" if ta else "—",
                    f"{tb['avgFps']}" if tb else "—",
                    fmt_delta(ta["avgFps"] if ta else None, tb["avgFps"] if tb else None, "", lower_better=False),
                ),
                (
                    "Update 均值 / 峰值",
                    f"{ta['avgUpdMs']} / {ta['maxUpdMs']} ms" if ta else "—",
                    f"{tb['avgUpdMs']} / {tb['maxUpdMs']} ms" if tb else "—",
                    fmt_delta(ta["avgUpdMs"] if ta else None, tb["avgUpdMs"] if tb else None, " ms", lower_better=True),
                ),
                (
                    "Draw 均值 / 峰值",
                    f"{ta['avgDrawMs']} / {ta['maxDrawMs']} ms" if ta else "—",
                    f"{tb['avgDrawMs']} / {tb['maxDrawMs']} ms" if tb else "—",
                    fmt_delta(ta["avgDrawMs"] if ta else None, tb["avgDrawMs"] if tb else None, " ms", lower_better=True),
                ),
                (
                    "掉帧次数 (>33ms / >50ms)",
                    f"{ta['totalGapsOver33Ms']} / {ta['totalGapsOver50Ms']}" if ta else "—",
                    f"{tb['totalGapsOver33Ms']} / {tb['totalGapsOver50Ms']}" if tb else "—",
                    fmt_delta(
                        float(ta["totalGapsOver33Ms"]) if ta else None,
                        float(tb["totalGapsOver33Ms"]) if tb else None,
                        "",
                        lower_better=True,
                    ),
                ),
                (
                    "GC 次数 (Gen0/1/2)",
                    f"{ta['totalGc0']}/{ta['totalGc1']}/{ta['totalGc2']}" if ta else "—",
                    f"{tb['totalGc0']}/{tb['totalGc1']}/{tb['totalGc2']}" if tb else "—",
                    "—",
                ),
            ]
        )

    rows.append(
        (
            "日志报错 (ERR/WARN/ALERT)",
            f"{a['logs']['errors']}/{a['logs']['warns']}/{a['logs']['alerts']}",
            f"{b['logs']['errors']}/{b['logs']['warns']}/{b['logs']['alerts']}",
            "—",
        )
    )

    print(f"| {'指标':<24} | {la:<24} | {lb:<24} | {'变化 (B - A)':<26} |")
    print(f"| {'-'*24} | {'-'*24} | {'-'*24} | {'-'*26} |")
    for k, va, vb, vd in rows:
        print(f"| {k:<24} | {va:<24} | {vb:<24} | {vd:<26} |")

    print(f"\nTop 5 耗时线程 ({la}):")
    for t in a["cpu"]["topThreads"][:5]:
        print(f"  - {t['comm']:<18} (tid={t['tid']}): {t['avgCpuPercent']}%")
    print(f"\nTop 5 耗时线程 ({lb}):")
    for t in b["cpu"]["topThreads"][:5]:
        print(f"  - {t['comm']:<18} (tid={t['tid']}): {t['avgCpuPercent']}%")


def cmd_list(_args: argparse.Namespace) -> None:
    if not RESULTS_DIR.exists():
        print("暂无已保存的测试记录。")
        return
    files = sorted(RESULTS_DIR.glob("*.json"))
    if not files:
        print("暂无已保存的测试记录。")
        return
    for f in files:
        try:
            d = json.loads(f.read_text(encoding="utf-8"))
            print(
                f"- {d['label']:<22} | {d.get('recordedAt','')} | {d['durationSec']}s | "
                f"CPU={d['cpu']['avgTotalPercent']}% | RSS={d['memory']['avgRssMb']}MB | "
                f"FPS={d['frameTelemetry']['avgFps'] if d.get('frameTelemetry') else '--'}"
            )
        except Exception:
            print(f"- {f.name}")


def main() -> None:
    parser = argparse.ArgumentParser(description="SMAPI Android 跑图性能监测与对比脚本")
    parser.add_argument("-s", "--serial", default=None, help="指定 adb 设备序列号或 IP:端口")
    sub = parser.add_subparsers(dest="cmd", required=True)

    p_rec = sub.add_parser("record", help="开始监测当前运行中的游戏进程")
    p_rec.add_argument("label", help="本次测试标签，例如 smapi-4.5.2.5 或 smapi-4.5.2.6")
    p_rec.add_argument("-d", "--duration", type=float, default=None, help="定时秒数（不填则手动按 Ctrl+C 结束）")
    p_rec.add_argument("-i", "--interval", type=float, default=2.0, help="采样间隔秒数，默认 2 秒")
    p_rec.set_defaults(func=cmd_record)

    p_cmp = sub.add_parser("compare", help="对比两次测试记录")
    p_cmp.add_argument("a", help="对照组 A（标签名或 json 路径）")
    p_cmp.add_argument("b", help="实验组 B（标签名或 json 路径）")
    p_cmp.set_defaults(func=cmd_compare)

    p_ls = sub.add_parser("list", help="列出已保存的测试记录")
    p_ls.set_defaults(func=cmd_list)

    args = parser.parse_args()
    args.func(args)


if __name__ == "__main__":
    main()
