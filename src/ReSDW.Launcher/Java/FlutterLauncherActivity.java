package com.resdw.launcher;

import android.app.Activity;
import android.content.Intent;
import android.content.res.Configuration;
import android.net.Uri;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.util.Log;

import androidx.annotation.NonNull;
import androidx.core.view.WindowCompat;

import java.lang.reflect.Method;
import java.util.HashMap;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

import io.flutter.embedding.android.FlutterActivity;
import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.plugin.common.EventChannel;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;

/**
 * Native Android Flutter UI Host Activity running in the main process.
 * Communicates with the C# RpcDispatcher via Application-level exported methods and
 * launches the isolated :game process (SMAPIActivity) cleanly via Intent.
 */
public class FlutterLauncherActivity extends FlutterActivity {
    private static final String TAG = "ReSDW-Flutter";
    private static final String RPC_CHANNEL = "com.resdw.launcher/rpc";
    private static final String EVENT_CHANNEL = "com.resdw.launcher/events";

    public static final int REQUEST_PICK_MOD_ARCHIVE = 4001;
    public static final int REQUEST_PICK_SAVE_ARCHIVE = 4002;
    public static final int REQUEST_PICK_MODFIX_ARCHIVE = 4003;
    public static final int REQUEST_PICK_SMAPI_ARCHIVE = 4004;

    private final Handler mainHandler = new Handler(Looper.getMainLooper());
    private final ConcurrentHashMap<String, MethodChannel.Result> pendingResults = new ConcurrentHashMap<>();
    private volatile EventChannel.EventSink eventSink;

    private Method appAttachMethod;
    private Method appInvokeMethod;
    private Method appImportMethod;
    private Method appResumedMethod;
    private Method appConfigChangedMethod;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        WindowCompat.setDecorFitsSystemWindows(getWindow(), false);
        bindApplicationMethods();
        invokeAttach();
        super.onCreate(savedInstanceState);
        handleExternalImportIntent(getIntent());
    }

    private void bindApplicationMethods() {
        try {
            Object app = getApplication();
            Class<?> cls = app.getClass();
            appAttachMethod = cls.getMethod("resdwAttachFlutterHost", Activity.class);
            appInvokeMethod = cls.getMethod("resdwInvoke", String.class, String.class, String.class);
            appImportMethod = cls.getMethod("resdwImportUri", String.class, String.class);
            appResumedMethod = cls.getMethod("resdwOnHostResumed");
            appConfigChangedMethod = cls.getMethod("resdwOnConfigChanged");
        } catch (Throwable t) {
            Log.e(TAG, "Failed to bind ReSdwApplication bridge methods", t);
        }
    }

    private void invokeAttach() {
        try {
            if (appAttachMethod != null) {
                appAttachMethod.invoke(getApplication(), this);
            }
        } catch (Throwable t) {
            Log.e(TAG, "resdwAttachFlutterHost failed", t);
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
                        if (appInvokeMethod == null) {
                            bindApplicationMethods();
                            invokeAttach();
                        }
                        appInvokeMethod.invoke(getApplication(), id, method, payloadJson != null ? payloadJson : "{}");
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

    public void completeRpc(final String id, final boolean ok, final String dataJson, final String error) {
        mainHandler.post(new Runnable() {
            @Override
            public void run() {
                MethodChannel.Result res = pendingResults.remove(id);
                if (res == null) return;
                if (ok) {
                    res.success(dataJson);
                } else {
                    res.error("RPC_ERROR", error != null ? error : "Unknown error", null);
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
    protected void onResume() {
        super.onResume();
        try {
            if (appResumedMethod != null) {
                appResumedMethod.invoke(getApplication());
            }
        } catch (Throwable ignored) {
        }
    }

    @Override
    public void onConfigurationChanged(@NonNull Configuration newConfig) {
        super.onConfigurationChanged(newConfig);
        try {
            if (appConfigChangedMethod != null) {
                appConfigChangedMethod.invoke(getApplication());
            }
        } catch (Throwable ignored) {
        }
    }

    @Override
    protected void onNewIntent(@NonNull Intent intent) {
        super.onNewIntent(intent);
        handleExternalImportIntent(intent);
    }

    @Override
    protected void onActivityResult(int requestCode, int resultCode, Intent data) {
        super.onActivityResult(requestCode, resultCode, data);
        if (resultCode != Activity.RESULT_OK || data == null || data.getData() == null) return;
        Uri uri = data.getData();
        String kind = null;
        if (requestCode == REQUEST_PICK_MOD_ARCHIVE) {
            kind = "mod";
        } else if (requestCode == REQUEST_PICK_SAVE_ARCHIVE) {
            kind = "save";
        } else if (requestCode == REQUEST_PICK_MODFIX_ARCHIVE) {
            kind = "modfix";
        } else if (requestCode == REQUEST_PICK_SMAPI_ARCHIVE) {
            kind = "smapi";
        }
        if (kind != null) {
            dispatchImport(uri.toString(), kind);
        }
    }

    private void handleExternalImportIntent(Intent intent) {
        if (intent == null) return;
        String sharedUri = intent.getStringExtra("shared_archive_uri");
        if (sharedUri == null || sharedUri.isEmpty()) return;
        intent.removeExtra("shared_archive_uri");
        dispatchImport(sharedUri, "mod");
    }

    private void dispatchImport(String uriString, String kind) {
        try {
            if (appImportMethod != null) {
                appImportMethod.invoke(getApplication(), uriString, kind);
            }
        } catch (Throwable t) {
            Log.e(TAG, "resdwImportUri failed", t);
        }
    }
}
