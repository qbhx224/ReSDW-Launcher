package org.qbhx.resdwlauncher;

import android.app.Activity;
import android.content.ClipData;
import android.content.Context;
import android.content.Intent;
import android.content.res.Configuration;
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

import io.flutter.FlutterInjector;
import io.flutter.embedding.android.FlutterActivity;
import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.embedding.engine.FlutterEngineGroup;
import io.flutter.embedding.engine.dart.DartExecutor;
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
    private static final String RPC_CHANNEL = "org.qbhx.resdwlauncher/rpc";
    private static final String EVENT_CHANNEL = "org.qbhx.resdwlauncher/events";

    public static final int REQUEST_PICK_MOD_ARCHIVE = 4001;
    public static final int REQUEST_PICK_SAVE_ARCHIVE = 4002;
    public static final int REQUEST_PICK_SMAPI_ARCHIVE = 4004;
    public static final int REQUEST_PICK_MOD_PROFILE = 4005;
    public static final int REQUEST_PICK_MOD_OVERLAY = 4006;
    public static final int REQUEST_PICK_PORTRAIT_PACK = 4007;
    public static final int REQUEST_PICK_MOD_TRANSLATION = 4008;
    public static final int REQUEST_PICK_DOWNLOAD_DIR = 4009;

    private static final String EXTRA_OPEN_MOD_DOWNLOADS = "resdw_open_mod_downloads";
    private static volatile FlutterEngineGroup sharedEngineGroup;

    public static synchronized FlutterEngineGroup getOrCreateEngineGroup(@NonNull Context context) {
        if (sharedEngineGroup == null) {
            sharedEngineGroup = new FlutterEngineGroup(context.getApplicationContext());
        }
        return sharedEngineGroup;
    }

    @NonNull
    public static FlutterEngine createSecondaryEngine(@NonNull Context context, @NonNull String dartEntrypoint) {
        FlutterEngineGroup group = getOrCreateEngineGroup(context);
        String bundlePath = FlutterInjector.instance().flutterLoader().findAppBundlePath();
        DartExecutor.DartEntrypoint entrypoint = new DartExecutor.DartEntrypoint(bundlePath, dartEntrypoint);
        return group.createAndRunEngine(context, entrypoint);
    }

    @Nullable
    @Override
    public FlutterEngine provideFlutterEngine(@NonNull Context context) {
        return getOrCreateEngineGroup(context).createAndRunDefaultEngine(context);
    }

    private final Handler mainHandler = new Handler(Looper.getMainLooper());
    private final ConcurrentHashMap<String, MethodChannel.Result> pendingResults = new ConcurrentHashMap<>();
    private volatile EventChannel.EventSink eventSink;
    private volatile boolean pendingOpenModDownloads = false;
    private boolean hasResumedOnce = false;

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
                    if (pendingOpenModDownloads) {
                        pendingOpenModDownloads = false;
                        mainHandler.postDelayed(new Runnable() {
                            @Override
                            public void run() {
                                emitEvent("openModDownloads", "{}");
                            }
                        }, 350);
                    }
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
    protected void onResume() {
        super.onResume();
        if (!hasResumedOnce) {
            hasResumedOnce = true;
            return;
        }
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

        String kind = null;
        if (requestCode == REQUEST_PICK_MOD_ARCHIVE) {
            kind = "mod";
        } else if (requestCode == REQUEST_PICK_SAVE_ARCHIVE) {
            kind = "save";
        } else if (requestCode == REQUEST_PICK_SMAPI_ARCHIVE) {
            kind = "smapi";
        } else if (requestCode == REQUEST_PICK_MOD_PROFILE) {
            kind = "profile";
        } else if (requestCode == REQUEST_PICK_MOD_OVERLAY) {
            kind = "mod_overlay";
        } else if (requestCode == REQUEST_PICK_PORTRAIT_PACK) {
            kind = "mod_portrait";
        } else if (requestCode == REQUEST_PICK_MOD_TRANSLATION) {
            kind = "mod_translation";
        } else if (requestCode == REQUEST_PICK_DOWNLOAD_DIR) {
            kind = "download_dir";
        }
        if (kind != null) {
            dispatchImportList(uris, kind);
        }
    }

    private void handleExternalImportIntent(Intent intent) {
        if (intent == null) return;
        if (intent.getBooleanExtra(EXTRA_OPEN_MOD_DOWNLOADS, false)) {
            intent.removeExtra(EXTRA_OPEN_MOD_DOWNLOADS);
            startActivity(new Intent(this, ModDownloadsActivity.class));
        }
        ArrayList<String> multi = intent.getStringArrayListExtra("shared_archive_uris");
        if (multi != null && !multi.isEmpty()) {
            intent.removeExtra("shared_archive_uris");
            dispatchImportList(multi, "auto");
        }
    }

    private void dispatchImportList(List<String> uriStrings, String kind) {
        try {
            if (appImportMethod != null) {
                JSONArray arr = new JSONArray();
                for (String s : uriStrings) arr.put(s);
                appImportMethod.invoke(getApplication(), arr.toString(), kind);
            }
        } catch (Throwable t) {
            Log.e(TAG, "resdwImportUri failed", t);
        }
    }
}
