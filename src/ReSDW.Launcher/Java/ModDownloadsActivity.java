package org.qbhx.resdwlauncher;

import android.app.Activity;
import android.content.ClipData;
import android.content.Context;
import android.content.Intent;
import android.net.Uri;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.util.Log;

import androidx.annotation.NonNull;
import androidx.annotation.Nullable;
import androidx.core.view.WindowCompat;

import org.json.JSONArray;

import java.lang.reflect.Method;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

import io.flutter.embedding.android.FlutterActivity;
import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.plugin.common.EventChannel;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;

/**
 * Independent 3rd-layer Activity hosting the shared Flutter ModDownloadsPage via FlutterEngineGroup.
 * Can be pushed on top of either FlutterLauncherActivity (Layer 1) or ModBrowserActivity (Layer 2)
 * so native back navigation and predictive back gestures return cleanly to the caller layer.
 */
public class ModDownloadsActivity extends FlutterActivity {
    private static final String TAG = "ReSDW-Downloads";
    private static final String RPC_CHANNEL = "org.qbhx.resdwlauncher/rpc";
    private static final String EVENT_CHANNEL = "org.qbhx.resdwlauncher/events";

    private final Handler mainHandler = new Handler(Looper.getMainLooper());
    private final ConcurrentHashMap<String, MethodChannel.Result> pendingResults = new ConcurrentHashMap<>();
    private volatile EventChannel.EventSink eventSink;

    private Method appRegisterSecondaryMethod;
    private Method appUnregisterSecondaryMethod;
    private Method appInvokeFromMethod;
    private Method appImportMethod;

    @Override
    protected void onCreate(@Nullable Bundle savedInstanceState) {
        WindowCompat.setDecorFitsSystemWindows(getWindow(), false);
        bindApplicationMethods();
        invokeRegisterSecondary(true);
        super.onCreate(savedInstanceState);
    }

    @Override
    protected void onDestroy() {
        invokeRegisterSecondary(false);
        pendingResults.clear();
        eventSink = null;
        super.onDestroy();
    }

    @Nullable
    @Override
    public FlutterEngine provideFlutterEngine(@NonNull Context context) {
        return FlutterLauncherActivity.createSecondaryEngine(context, "downloadsMain");
    }

    @Override
    public boolean shouldDestroyEngineWithHost() {
        return true;
    }

    private void bindApplicationMethods() {
        try {
            Object app = getApplication();
            Class<?> cls = app.getClass();
            appRegisterSecondaryMethod = cls.getMethod("resdwRegisterSecondaryHost", Activity.class);
            appUnregisterSecondaryMethod = cls.getMethod("resdwUnregisterSecondaryHost", Activity.class);
            appInvokeFromMethod = cls.getMethod("resdwInvokeFrom", Activity.class, String.class, String.class, String.class);
            appImportMethod = cls.getMethod("resdwImportUri", String.class, String.class);
        } catch (Throwable t) {
            Log.e(TAG, "Failed to bind ReSdwApplication secondary bridge methods", t);
        }
    }

    private void invokeRegisterSecondary(boolean register) {
        try {
            Method m = register ? appRegisterSecondaryMethod : appUnregisterSecondaryMethod;
            if (m != null) {
                m.invoke(getApplication(), this);
            }
        } catch (Throwable t) {
            Log.e(TAG, "Secondary host registration failed", t);
        }
    }

    @Override
    public void configureFlutterEngine(@NonNull FlutterEngine flutterEngine) {
        super.configureFlutterEngine(flutterEngine);

        new MethodChannel(flutterEngine.getDartExecutor().getBinaryMessenger(), RPC_CHANNEL)
            .setMethodCallHandler(new MethodChannel.MethodCallHandler() {
                @Override
                public void onMethodCall(@NonNull MethodCall call, @NonNull MethodChannel.Result result) {
                    if (!"invoke".equals(call.method)) {
                        result.notImplemented();
                        return;
                    }
                    String id = call.argument("id");
                    String method = call.argument("method");
                    String payloadJson = call.argument("payload");
                    if (id == null || method == null) {
                        result.error("INVALID_ARGS", "Missing id or method", null);
                        return;
                    }
                    pendingResults.put(id, result);
                    try {
                        if (appInvokeFromMethod == null) {
                            bindApplicationMethods();
                            invokeRegisterSecondary(true);
                        }
                        appInvokeFromMethod.invoke(
                            getApplication(),
                            ModDownloadsActivity.this,
                            id,
                            method,
                            payloadJson != null ? payloadJson : "{}"
                        );
                    } catch (Throwable t) {
                        pendingResults.remove(id);
                        result.error("BRIDGE_ERROR", String.valueOf(t.getMessage()), null);
                    }
                }
            });

        new EventChannel(flutterEngine.getDartExecutor().getBinaryMessenger(), EVENT_CHANNEL)
            .setStreamHandler(new EventChannel.StreamHandler() {
                @Override
                public void onListen(Object arguments, EventChannel.EventSink events) {
                    eventSink = events;
                }

                @Override
                public void onCancel(Object arguments) {
                    eventSink = null;
                }
            });
    }

    public void completeRpc(final String id, final boolean ok, final String dataJson, final String error, final String errorCode) {
        mainHandler.post(new Runnable() {
            @Override
            public void run() {
                MethodChannel.Result res = pendingResults.remove(id);
                if (res == null) return;
                if (ok) {
                    res.success(dataJson);
                } else {
                    String code = (errorCode != null && !errorCode.isEmpty()) ? errorCode : "RPC_ERROR";
                    String msg = (error != null && !error.isEmpty()) ? error : "Unknown error";
                    res.error(code, msg, null);
                }
            }
        });
    }

    public void emitEvent(final String eventName, final String payloadJson) {
        mainHandler.post(new Runnable() {
            @Override
            public void run() {
                EventChannel.EventSink sink = eventSink;
                if (sink == null) return;
                Map<String, String> map = new HashMap<>();
                map.put("name", eventName);
                map.put("payload", payloadJson != null ? payloadJson : "{}");
                sink.success(map);
            }
        });
    }

    @Override
    protected void onActivityResult(int requestCode, int resultCode, Intent data) {
        super.onActivityResult(requestCode, resultCode, data);
        if (resultCode != Activity.RESULT_OK || data == null) return;

        List<String> uris = new ArrayList<>();
        ClipData clip = data.getClipData();
        if (clip != null && clip.getItemCount() > 0) {
            for (int i = 0; i < clip.getItemCount(); i++) {
                Uri u = clip.getItemAt(i).getUri();
                if (u != null) uris.add(u.toString());
            }
        } else if (data.getData() != null) {
            uris.add(data.getData().toString());
        }
        if (uris.isEmpty()) return;

        if (requestCode == FlutterLauncherActivity.REQUEST_PICK_DOWNLOAD_DIR && appImportMethod != null) {
            try {
                JSONArray arr = new JSONArray();
                for (String u : uris) arr.put(u);
                appImportMethod.invoke(getApplication(), arr.toString(), "download_dir");
            } catch (Throwable t) {
                Log.e(TAG, "resdwImportUri failed", t);
            }
        }
    }
}
