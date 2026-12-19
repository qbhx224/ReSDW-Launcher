import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/coop_api.dart';
import '../l10n/l10n.dart';
import '../models/remote_coop.dart';
import '../widgets/md3_components.dart';

const _selfHostDockerCmd =
    'docker run -d --name easytier-relay --restart always --network host '
    'easytier/easytier:v2.6.4 easytier-core '
    '--listeners tcp://0.0.0.0:11010 udp://0.0.0.0:11010';

extension on CoopStatus {
  String phase(AppLocalizations l) => switch (state) {
    CoopState.idle => l.coopTitle,
    CoopState.selectingNodes => l.coopSelecting,
    CoopState.connecting => l.coopConnecting,
    CoopState.waitingForHost => l.coopWaiting,
    CoopState.peerConnected || CoopState.gameReady =>
      role == CoopRole.host
          ? (peerCount == 0 ? l.coopWaitFriends : l.coopFriends)
          : l.coopConnected,
    CoopState.reconnecting => l.coopRetrying,
    CoopState.failed => l.coopFailed,
    CoopState.disconnecting => l.coopStopping,
  };

  String summary(AppLocalizations l) {
    if (transport == null) return phase(l);
    final mode = transport == CoopTransport.p2p ? l.coopP2p : l.coopRelay;
    return rttMs == null ? mode : '$mode · $rttMs ms';
  }
}

// A covered route, hidden Start tab or paused app must not keep polling.
abstract class _RoomState<T extends StatefulWidget> extends State<T>
    with WidgetsBindingObserver {
  CoopApi get api;
  bool get visible => true;
  CoopStatus status = CoopStatus.fromJson({});
  bool unavailable = false;
  bool _current = false, _watching = false;
  Timer? _timer;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _current = ModalRoute.isCurrentOf(context) ?? true;
    _sync();
  }

  @override
  void didUpdateWidget(covariant T oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _sync();

  void _sync() {
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    final watch =
        visible &&
        _current &&
        (lifecycle == null || lifecycle == AppLifecycleState.resumed);
    if (_watching == watch) return;
    _watching = watch;
    _timer?.cancel();
    _generation++;
    if (watch) refresh();
  }

  Future<void> refresh() async {
    final generation = ++_generation;
    try {
      final next = await api.getStatus();
      if (mounted && generation == _generation) updateStatus(next);
    } catch (_) {
      if (mounted && generation == _generation) {
        setState(() => unavailable = true);
        _schedule();
      }
    }
  }

  void updateStatus(CoopStatus next) {
    _generation++;
    setState(() {
      status = next;
      unavailable = false;
    });
    _schedule();
  }

  void _schedule() {
    _timer?.cancel();
    if (_watching && status.active) {
      _timer = Timer(const Duration(seconds: 2), refresh);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }
}

class RemoteCoopEntry extends StatefulWidget {
  final bool visible;
  final VoidCallback? onLaunch;
  final VoidCallback? onOpenSmapi;
  const RemoteCoopEntry({
    super.key,
    required this.visible,
    this.onLaunch,
    this.onOpenSmapi,
  });

  @override
  State<RemoteCoopEntry> createState() => _EntryState();
}

class _EntryState extends _RoomState<RemoteCoopEntry> {
  @override
  final api = CoopApi.instance;
  @override
  bool get visible => widget.visible;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l = context.l10n;
    final active = status.active;
    final accentColor = active
        ? (status.transport == CoopTransport.p2p
              ? const Color(0xFF2E7D32)
              : cs.primary)
        : cs.primary;

    return Material(
      color: cs.surface.withValues(alpha: isDark ? 0.24 : 0.65),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: active
              ? accentColor.withValues(alpha: 0.45)
              : cs.outlineVariant.withValues(alpha: 0.35),
          width: active ? 1.1 : 0.9,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => RemoteCoopPage(
              api: api,
              onLaunch: widget.onLaunch,
              onOpenSmapi: widget.onOpenSmapi,
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
          child: Row(
            children: [
              Icon(
                active ? Icons.wifi_tethering_rounded : Icons.public_rounded,
                size: 18,
                color: accentColor,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l.coopTitle,
                      style: TextStyle(
                        fontSize: 10.5,
                        color: cs.onPrimaryContainer.withValues(alpha: 0.72),
                      ),
                    ),
                    AutoMarqueeText(
                      active ? status.summary(l) : l.coopEntryIdleSubtitle,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: active ? accentColor : cs.onPrimaryContainer,
                      ),
                    ),
                  ],
                ),
              ),
              if (active) ...[
                Container(
                  width: 8,
                  height: 8,
                  margin: const EdgeInsets.only(right: 6),
                  decoration: BoxDecoration(
                    color: accentColor,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
              Icon(Icons.chevron_right_rounded, size: 18, color: cs.primary),
            ],
          ),
        ),
      ),
    );
  }
}

class RemoteCoopPage extends StatefulWidget {
  final CoopApi? api;
  final VoidCallback? onLaunch;
  final VoidCallback? onOpenSmapi;
  const RemoteCoopPage({
    super.key,
    this.api,
    this.onLaunch,
    this.onOpenSmapi,
  });
  @override
  State<RemoteCoopPage> createState() => _PageState();
}

class _PageState extends _RoomState<RemoteCoopPage> {
  @override
  late final api = widget.api ?? CoopApi.instance;
  final port = TextEditingController(text: '24642');
  final invite = TextEditingController();
  final custom = TextEditingController();
  CoopInvitePreview? preview;
  List<CoopRelay>? relays;
  Map<String, int>? timings;
  bool busy = false, invalid = false, badPort = false;
  bool _joinMode = false;
  bool _showInvite = false;
  Timer? debounce;
  CoopPreflight? check;
  CoopStrategy strategy = CoopStrategy.smart;

  @override
  void initState() {
    super.initState();
    checkEnvironment();
  }

  Future<void> checkEnvironment() async {
    try {
      final result = await api.preflight();
      if (mounted) setState(() => check = result);
    } catch (_) {
      if (mounted) notify(context.l10n.coopFailed);
    }
  }

  void _openDiagnostics() => showDialog<void>(
    context: context,
    builder: (_) => _DiagnosticsDialog(
      api: api,
      notify: notify,
      onCheck: (value) {
        if (mounted) setState(() => check = value);
      },
    ),
  );

  @override
  void dispose() {
    debounce?.cancel();
    port.dispose();
    invite.dispose();
    custom.dispose();
    super.dispose();
  }

  void notify(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> run(Future<void> Function() action, {String? error}) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await action();
    } catch (e) {
      if (!mounted) return;
      final l = context.l10n;
      notify(switch (e) {
        PlatformException(code: 'PORT_IN_USE') => l.coopPortBusy,
        PlatformException(code: 'NO_CUSTOM_RELAY') => l.coopNoCustom,
        _ => error ?? l.coopFailed,
      });
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _confirmAndRun(Future<CoopStatus> Function() action) async {
    final result = check;
    if (result != null && !result.ready) {
      final l = context.l10n;
      final proceed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(l.coopPreflightWarnTitle),
          content: Text(l.coopPreflightWarnBody),
          actions: [
            if (widget.onOpenSmapi != null)
              TextButton(
                onPressed: () {
                  Navigator.of(ctx).pop(false);
                  Navigator.of(context).pop();
                  widget.onOpenSmapi!();
                },
                child: Text(l.coopOpenSmapi),
              ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(l.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(l.coopContinueAnyway),
            ),
          ],
        ),
      );
      if (proceed != true || !mounted) return;
    }
    await changeRoom(action);
  }

  Future<void> changeRoom(Future<CoopStatus> Function() action) =>
      run(() async {
        if (!status.active) {
          updateStatus(CoopStatus.fromJson({'state': 'SelectingNodes'}));
        }
        late final CoopStatus next;
        try {
          next = await action();
        } catch (_) {
          if (mounted) await refresh();
          rethrow;
        }
        if (!mounted) return;
        debounce?.cancel();
        invite.clear();
        preview = null;
        invalid = false;
        updateStatus(next);
      });

  void parse(String value) {
    debounce?.cancel();
    setState(() {
      preview = null;
      invalid = false;
    });
    if (value.trim().isEmpty) return;
    debounce = Timer(const Duration(milliseconds: 220), () async {
      CoopInvitePreview? result;
      try {
        result = await api.parseInvite(value.trim());
      } catch (_) {
        // Avoid displaying any part of an invalid secret or platform exception.
      }
      if (!mounted || invite.text != value) return;
      setState(() {
        preview = result;
        invalid = result == null;
      });
    });
  }

  Future<void> loadNodes() async {
    final saved = await api.getStrategy();
    final nodes = await api.getRelays();
    if (!mounted) return;
    setState(() {
      strategy = saved;
      relays = nodes;
      custom.text = nodes.where((n) => n.custom).map((n) => n.uri).join('\n');
      timings = null;
    });
  }

  void _showSelfHostDialog(AppLocalizations l) {
    final cs = Theme.of(context).colorScheme;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.coopSelfHostTitle),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l.coopSelfHostBody, style: const TextStyle(height: 1.45)),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const SelectableText(
                  _selfHostDockerCmd,
                  style: TextStyle(fontFamily: 'monospace', fontSize: 12),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.copy_rounded, size: 18),
            label: Text(l.coopCopyCommand),
            onPressed: () async {
              await Clipboard.setData(
                const ClipboardData(text: _selfHostDockerCmd),
              );
              if (!mounted) return;
              notify(l.coopCommandCopied);
            },
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(l.close),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return PopScope(
      canPop: !busy,
      child: SubPageScaffold(
        title: l.coopTitle,
        actions: [
          IconButton(
            tooltip: l.coopDiagnose,
            icon: const Icon(Icons.monitor_heart_outlined),
            onPressed: busy ? null : _openDiagnostics,
          ),
        ],
        onRefresh: () async {
          await Future.wait([refresh(), checkEnvironment()]);
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (check case final result? when !result.ready) ...[
              SectionCard(
                icon: Icons.warning_amber_rounded,
                title: l.coopPreflight,
                warning: true,
                children: [
                  ..._requirements(l, result),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (widget.onOpenSmapi != null)
                        FilledButton.tonalIcon(
                          onPressed: () {
                            Navigator.of(context).pop();
                            widget.onOpenSmapi!();
                          },
                          icon: const Icon(Icons.extension_outlined, size: 18),
                          label: Text(l.coopOpenSmapi),
                        ),
                      TextButton.icon(
                        onPressed: busy ? null : () => run(checkEnvironment),
                        icon: const Icon(Icons.refresh),
                        label: Text(l.coopRecheck),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 14),
            ],
            if (busy) ...[
              const LinearProgressIndicator(),
              const SizedBox(height: 12),
            ],
            if (unavailable || status.state == CoopState.failed) ...[
              GlassSurfaceCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.error_outline_rounded,
                      color: Theme.of(context).colorScheme.error,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        l.coopFailed,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    TextButton(onPressed: refresh, child: Text(l.retry)),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (status.active)
              roomCard(l)
            else ...[
              SegmentedButton<bool>(
                segments: [
                  ButtonSegment<bool>(
                    value: false,
                    icon: const Icon(Icons.add_home_outlined, size: 18),
                    label: Text(l.coopCreate),
                  ),
                  ButtonSegment<bool>(
                    value: true,
                    icon: const Icon(Icons.group_add_outlined, size: 18),
                    label: Text(l.coopJoin),
                  ),
                ],
                selected: {_joinMode},
                onSelectionChanged: busy
                    ? null
                    : (sel) => setState(() => _joinMode = sel.first),
              ),
              const SizedBox(height: 14),
              if (!_joinMode) ...[
                createCard(l),
                const SizedBox(height: 14),
                nodeCard(l),
              ] else
                joinCard(l),
            ],
          ],
        ),
      ),
    );
  }

  Widget createCard(AppLocalizations l) {
    final cs = Theme.of(context).colorScheme;
    return SectionCard(
      icon: Icons.add_home_outlined,
      title: l.coopCreate,
      children: [
        Text(
          l.coopCreateDesc,
          style: TextStyle(
            fontSize: 13,
            color: cs.onSurfaceVariant,
            height: 1.45,
          ),
        ),
        SizedBox(
          height: 48,
          child: FilledButton.icon(
            icon: const Icon(Icons.wifi_tethering_rounded),
            onPressed: busy
                ? null
                : () {
                    final value = port.text.trim();
                    final number = value.isEmpty
                        ? 24642
                        : int.tryParse(value, radix: 10);
                    if (number == null || number < 1024 || number > 65535) {
                      setState(() => badPort = true);
                      return;
                    }
                    _confirmAndRun(() => api.createRoom(number));
                  },
            label: Text(l.coopCreate),
          ),
        ),
        Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            dense: true,
            visualDensity: VisualDensity.compact,
            tilePadding: EdgeInsets.zero,
            childrenPadding: const EdgeInsets.only(top: 10),
            initiallyExpanded: badPort,
            title: Text(
              '${l.coopAdvanced} · ${l.coopPort} ${port.text.trim().isEmpty ? '24642' : port.text.trim()}',
              style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
            ),
            children: [
              TextField(
                controller: port,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: l.coopPort,
                  hintText: '24642',
                  errorText: badPort ? l.coopPortError : null,
                ),
                onChanged: (_) => setState(() => badPort = false),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget joinCard(AppLocalizations l) {
    final cs = Theme.of(context).colorScheme;
    return SectionCard(
      icon: Icons.group_add_outlined,
      title: l.coopJoin,
      children: [
        Text(
          l.coopJoinDesc,
          style: TextStyle(
            fontSize: 13,
            color: cs.onSurfaceVariant,
            height: 1.45,
          ),
        ),
        TextField(
          controller: invite,
          onChanged: parse,
          obscureText: !_showInvite,
          autocorrect: false,
          enableSuggestions: false,
          enabled: !busy,
          decoration: InputDecoration(
            labelText: l.coopInvite,
            hintText: 'RESDW1-…',
            errorText: invalid ? l.coopInvalid : null,
            errorMaxLines: 2,
            suffixIcon: Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: _showInvite ? l.coopHideInvite : l.coopShowInvite,
                    icon: Icon(
                      _showInvite
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      size: 20,
                    ),
                    onPressed: () => setState(() => _showInvite = !_showInvite),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: l.coopPaste,
                    icon: const Icon(Icons.content_paste_rounded, size: 20),
                    onPressed: () async {
                      try {
                        final value = (await Clipboard.getData(
                          Clipboard.kTextPlain,
                        ))?.text?.trim();
                        if (!mounted) return;
                        if (value == null || value.isEmpty) {
                          return notify(l.coopClipboard);
                        }
                        invite.text = value;
                        parse(value);
                      } catch (_) {
                        notify(l.coopClipboard);
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
        if (preview case final p?)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: cs.primaryContainer.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: cs.primary.withValues(alpha: 0.3)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${l.coopRoom} ${p.roomDisplayCode} · ${l.coopPort} ${p.hostPort}',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: cs.onSurface,
                  ),
                ),
                if (p.relays.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    p.relays.join('\n'),
                    style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                  ),
                ],
              ],
            ),
          ),
        SizedBox(
          height: 48,
          child: FilledButton.icon(
            icon: const Icon(Icons.login_rounded),
            onPressed: busy || preview == null
                ? null
                : () => _confirmAndRun(() => api.joinRoom(invite.text.trim())),
            label: Text(l.coopJoin),
          ),
        ),
      ],
    );
  }

  Widget _latencyBadge(AppLocalizations l, int? ms) {
    final cs = Theme.of(context).colorScheme;
    final Color fg;
    final Color bg;
    final String label;
    if (ms == null) {
      fg = cs.error;
      bg = cs.errorContainer.withValues(alpha: 0.55);
      label = l.coopOffline;
    } else if (ms < 100) {
      fg = const Color(0xFF1B5E20);
      bg = const Color(0xFFC8E6C9).withValues(alpha: 0.8);
      label = '$ms ms';
    } else if (ms <= 250) {
      fg = const Color(0xFFE65100);
      bg = const Color(0xFFFFE0B2).withValues(alpha: 0.8);
      label = '$ms ms';
    } else {
      fg = cs.error;
      bg = cs.errorContainer.withValues(alpha: 0.55);
      label = '$ms ms';
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }

  Widget nodeCard(AppLocalizations l) {
    final cs = Theme.of(context).colorScheme;
    return GlassSurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        shape: const Border(),
        collapsedShape: const Border(),
        childrenPadding: const EdgeInsets.only(top: 12, bottom: 10),
        title: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: cs.secondaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.hub_outlined,
                size: 20,
                color: cs.onSecondaryContainer,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: AutoMarqueeText(
                l.coopRelays,
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        onExpansionChanged: (open) {
          if (open && relays == null) run(loadNodes);
        },
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (relays != null) ...[
            DropdownButtonFormField<CoopStrategy>(
              key: ValueKey(strategy),
              initialValue: strategy,
              decoration: InputDecoration(labelText: l.coopStrategy),
              isExpanded: true,
              items: [
                for (final value in CoopStrategy.values)
                  DropdownMenuItem(
                    value: value,
                    child: Text(switch (value) {
                      CoopStrategy.smart => l.coopSmart,
                      CoopStrategy.preferCustom => l.coopPrefer,
                      CoopStrategy.customOnly => l.coopOnly,
                    }),
                  ),
              ],
              onChanged: busy
                  ? null
                  : (value) {
                      if (value == null) return;
                      run(() async {
                        try {
                          await api.saveStrategy(value);
                          if (mounted) setState(() => strategy = value);
                        } catch (_) {
                          if (mounted) await loadNodes();
                          rethrow;
                        }
                      });
                    },
            ),
            const SizedBox(height: 8),
            Text(l.coopHandshake, style: Theme.of(context).textTheme.bodySmall),
          ],
          if (relays == null && !busy)
            TextButton(onPressed: () => run(loadNodes), child: Text(l.retry)),
          for (final n in relays ?? <CoopRelay>[])
            ListTile(
              dense: true,
              visualDensity: VisualDensity.compact,
              contentPadding: EdgeInsets.zero,
              title: AutoMarqueeText(switch (n.source) {
                'online' => '${l.coopOnline} · ${n.name}',
                'builtIn' => '${l.coopBuiltIn} · ${n.name}',
                'cache' => '${l.coopCache} · ${n.name}',
                'custom' => l.coopUserNode,
                _ => n.name,
              }),
              subtitle: Text(n.uri, style: const TextStyle(fontSize: 12)),
              trailing: timings == null
                  ? null
                  : _latencyBadge(l, timings![n.uri]),
            ),
          if (relays != null) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton.icon(
                  icon: const Icon(Icons.speed, size: 18),
                  label: Text(l.coopProbe),
                  onPressed: busy
                      ? null
                      : () => run(() async {
                          final results = await api.probeRelays();
                          if (!mounted) return;
                          setState(
                            () => timings = {
                              for (final p in results)
                                p.relay.uri: p.handshakeMs,
                            },
                          );
                        }),
                ),
                TextButton.icon(
                  icon: const Icon(Icons.help_outline_rounded, size: 18),
                  label: Text(l.coopSelfHostGuide),
                  onPressed: () => _showSelfHostDialog(l),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: custom,
              enabled: !busy,
              minLines: 2,
              maxLines: 6,
              decoration: InputDecoration(
                labelText: l.coopCustom,
                hintText: 'tcp://…:11010',
              ),
            ),
            const SizedBox(height: 10),
            FilledButton.tonal(
              onPressed: busy
                  ? null
                  : () => run(() async {
                      await api.saveCustomRelays(
                        custom.text
                            .split('\n')
                            .map((v) => v.trim())
                            .where((v) => v.isNotEmpty)
                            .toList(),
                      );
                      await loadNodes();
                      notify(l.coopSaved);
                    }, error: l.coopRelayError),
              child: Text(l.save),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }

  Widget roomCard(AppLocalizations l) {
    final cs = Theme.of(context).colorScheme;
    final host = status.role == CoopRole.host;
    final secret = api.inviteFor(status);
    final connected =
        status.state == CoopState.peerConnected ||
        status.state == CoopState.gameReady;
    final Color statusColor = switch (status.state) {
      CoopState.peerConnected || CoopState.gameReady =>
        status.transport == CoopTransport.p2p
            ? const Color(0xFF2E7D32)
            : cs.primary,
      CoopState.failed => cs.error,
      _ => const Color(0xFFE65100),
    };

    return SectionCard(
      icon: Icons.wifi_tethering_rounded,
      title: status.roomDisplayCode == null
          ? l.coopTitle
          : '${l.coopRoom} ${status.roomDisplayCode} · ${host ? l.coopHost : l.coopGuest}',
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: statusColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: statusColor.withValues(alpha: 0.35)),
          ),
          child: Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: statusColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  status.phase(l),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: statusColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (connected && !host || status.state == CoopState.waitingForHost)
              Chip(label: Text(l.coopNetwork)),
            if (status.transport != null) Chip(label: Text(status.summary(l))),
            Chip(label: Text('${l.coopPeers} · ${status.peerCount}')),
          ],
        ),
        if (host)
          Text(l.coopHostHint, style: TextStyle(color: cs.onSurfaceVariant))
        else if (connected)
          Text(l.coopFarm, style: TextStyle(color: cs.onSurfaceVariant)),
        if (secret != null) ...[
          OutlinedButton.icon(
            icon: const Icon(Icons.copy_rounded, size: 18),
            label: Text(l.coopCopy),
            onPressed: () async {
              try {
                await Clipboard.setData(ClipboardData(text: secret));
                notify(l.coopCopied);
              } catch (_) {
                notify(l.coopClipboard);
              }
            },
          ),
          Text(
            l.coopPrivate,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: cs.onSurfaceVariant),
          ),
        ],
        SizedBox(
          height: 48,
          child: FilledButton.icon(
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text(l.startGame),
            onPressed:
                busy || widget.onLaunch == null || status.sessionId == null
                ? null
                : () {
                    Navigator.of(context).pop();
                    widget.onLaunch!();
                  },
          ),
        ),
        TextButton.icon(
          style: TextButton.styleFrom(foregroundColor: cs.error),
          icon: const Icon(Icons.link_off),
          label: Text(l.coopDisconnect),
          onPressed: busy ? null : () => changeRoom(api.disconnect),
        ),
      ],
    );
  }
}

class SectionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final List<Widget> children;
  final bool warning;
  const SectionCard({
    this.warning = false,
    super.key,
    required this.icon,
    required this.title,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return GlassSurfaceCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: warning ? cs.errorContainer : cs.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  icon,
                  size: 20,
                  color: warning ? cs.onErrorContainer : cs.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AutoMarqueeText(
                  title,
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          for (final child in children) ...[const SizedBox(height: 12), child],
        ],
      ),
    );
  }
}

List<Widget> _requirements(AppLocalizations l, CoopPreflight check) => [
  _CheckRow(check.smapi, l.coopSmapiOk),
  _CheckRow(check.installed, l.coopInstalled),
  _CheckRow(check.enabled, l.coopEnabled),
  _CheckRow(
    check.versionOk,
    '${l.coopVersion} ${check.version ?? "—"} (≥ ${check.minimum})',
  ),
  _CheckRow(check.remote, l.coopRemoteOn),
  if (!check.ready) Text(l.coopFix),
];

class _CheckRow extends StatelessWidget {
  const _CheckRow(this.ok, this.label);
  final bool? ok;
  final String label;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Icon(
            switch (ok) {
              true => Icons.check_circle_outline,
              false => Icons.cancel_outlined,
              null => Icons.hourglass_empty_rounded,
            },
            size: 19,
            color: ok == false
                ? cs.error
                : ok == true
                ? cs.primary
                : cs.onSurfaceVariant,
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(label)),
        ],
      ),
    );
  }
}

class _DiagnosticsDialog extends StatefulWidget {
  final CoopApi api;
  final ValueChanged<String> notify;
  final ValueChanged<CoopPreflight> onCheck;
  const _DiagnosticsDialog({
    required this.api,
    required this.notify,
    required this.onCheck,
  });

  @override
  State<_DiagnosticsDialog> createState() => _DiagnosticsDialogState();
}

class _DiagnosticsDialogState extends State<_DiagnosticsDialog> {
  CoopDiagnosis? result;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    diagnose();
  }

  Future<void> diagnose() async {
    setState(() {
      loading = true;
      result = null;
    });
    try {
      final next = await widget.api.diagnose();
      if (!mounted) return;
      widget.onCheck(next.preflight);
      setState(() => result = next);
    } catch (_) {
      // Do not expose platform exception text or network details.
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  List<Widget> checks(AppLocalizations l, CoopDiagnosis data) {
    final status = data.status;
    final host = status.role == CoopRole.host;
    return [
      ..._requirements(l, data.preflight),
      const Divider(),
      _CheckRow(
        data.running
            ? true
            : status.state == CoopState.failed
            ? false
            : null,
        'EasyTier · ${data.running
            ? (host ? l.coopHost : l.coopGuest)
            : status.state == CoopState.failed
            ? l.coopFailed
            : l.coopIdleHint}',
      ),
      if (data.running) ...[
        _CheckRow(
          data.assigned ? true : null,
          '${l.coopVirtual} · ${data.virtualIp ?? "—"}',
        ),
        _CheckRow(
          data.hasLink
              ? true
              : status.state == CoopState.reconnecting
              ? false
              : null,
          status.phase(l),
        ),
        _CheckRow(
          status.peerCount > 0 ? true : null,
          '${l.coopPeers} · ${status.peerCount}',
        ),
        if (status.transport != null) _CheckRow(true, status.summary(l)),
        if (data.suggestions.contains('checkNetwork')) Text(l.coopFailed),
        if (data.suggestions.contains('hostFarm')) Text(l.coopHostHint),
        if (!host)
          _CheckRow(data.farm, switch (data.farm) {
            true => l.coopFound,
            false => l.coopMissing,
            null => l.coopSkip,
          }),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final data = result;
    return AlertDialog(
      scrollable: true,
      title: Text(l.coopDiagnose),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (loading)
            const LinearProgressIndicator()
          else if (data == null)
            _CheckRow(false, l.coopFailed)
          else
            ...checks(l, data),
        ],
      ),
      actions: [
        TextButton(
          onPressed: loading ? null : diagnose,
          child: Text(l.coopRetest),
        ),
        FilledButton.tonal(
          onPressed: data == null
              ? null
              : () async {
                  try {
                    await Clipboard.setData(ClipboardData(text: data.report));
                    if (mounted) widget.notify(l.coopReportDone);
                  } catch (_) {
                    if (mounted) widget.notify(l.coopClipboard);
                  }
                },
          child: Text(l.coopReport),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.close),
        ),
      ],
    );
  }
}
