package org.qbhx.resdwlauncher.input;

import android.app.Activity;
import android.media.AudioManager;
import android.view.KeyEvent;
import android.view.MotionEvent;
import android.view.Window;
import java.lang.ref.WeakReference;
import java.lang.reflect.InvocationHandler;
import java.lang.reflect.InvocationTargetException;
import java.lang.reflect.Method;
import java.lang.reflect.Proxy;
import java.util.HashSet;

/**
 * Native Java Window.Callback proxy that blocks accidental touch/key input
 * during asynchronous SMAPI mod loading while still allowing volume keys.
 */
public final class NativeInputGuard {
    private static volatile boolean blocked = true;
    private static volatile WeakReference<Activity> current = new WeakReference<>(null);
    private static boolean ownsTouchFlag = false;

    private NativeInputGuard() {}

    public static void setBlocked(boolean value) {
        blocked = value;
        final Activity activity = current.get();
        if (activity != null) {
            activity.runOnUiThread(new Runnable() {
                @Override
                public void run() {
                    if (current.get() == activity && activity.getWindow() != null) {
                        updateWindow(activity.getWindow());
                    }
                }
            });
        }
    }

    private static void updateWindow(Window window) {
        if (blocked) {
            if ((window.getAttributes().flags & Window.FEATURE_OPTIONS_PANEL) == 0
                && (window.getAttributes().flags & 16) == 0) {
                ownsTouchFlag = true;
                window.addFlags(16); // FLAG_NOT_TOUCHABLE
            }
        } else if (ownsTouchFlag) {
            ownsTouchFlag = false;
            window.clearFlags(16);
        }
    }

    public static void install(final Activity activity) {
        if (activity == null || activity.getWindow() == null) return;
        Window window = activity.getWindow();
        if (current.get() == activity) {
            blocked = true;
            updateWindow(window);
            return;
        }
        current = new WeakReference<>(activity);
        ownsTouchFlag = false;
        blocked = true;
        updateWindow(window);

        final Window.Callback original = window.getCallback();
        final HashSet<Integer> swallowedKeys = new HashSet<>();
        final boolean[] swallowingTouch = { false };

        Window.Callback proxy = (Window.Callback) Proxy.newProxyInstance(
            Window.Callback.class.getClassLoader(),
            new Class<?>[] { Window.Callback.class },
            new InvocationHandler() {
                @Override
                public Object invoke(Object proxyObj, Method method, Object[] args) throws Throwable {
                    String name = method.getName();
                    if ("dispatchKeyEvent".equals(name) && args != null && args.length > 0 && args[0] instanceof KeyEvent) {
                        KeyEvent ev = (KeyEvent) args[0];
                        int code = ev.getKeyCode();
                        if (code == KeyEvent.KEYCODE_VOLUME_UP || code == KeyEvent.KEYCODE_VOLUME_DOWN) {
                            if (ev.getAction() == KeyEvent.ACTION_DOWN) {
                                AudioManager am = (AudioManager) activity.getSystemService(Activity.AUDIO_SERVICE);
                                if (am != null) {
                                    am.adjustStreamVolume(
                                        AudioManager.STREAM_MUSIC,
                                        code == KeyEvent.KEYCODE_VOLUME_UP ? AudioManager.ADJUST_RAISE : AudioManager.ADJUST_LOWER,
                                        AudioManager.FLAG_SHOW_UI
                                    );
                                }
                            }
                            return true;
                        }
                        if (blocked || code < 0 || swallowedKeys.contains(code)) {
                            if (ev.getAction() == KeyEvent.ACTION_DOWN) swallowedKeys.add(code);
                            if (ev.getAction() == KeyEvent.ACTION_UP) swallowedKeys.remove(code);
                            return true;
                        }
                    } else if ("dispatchTouchEvent".equals(name) && args != null && args.length > 0 && args[0] instanceof MotionEvent) {
                        MotionEvent ev = (MotionEvent) args[0];
                        int action = ev.getActionMasked();
                        if (!blocked && action == MotionEvent.ACTION_DOWN) {
                            swallowingTouch[0] = false;
                        }
                        if (blocked || swallowingTouch[0]) {
                            swallowingTouch[0] = !(action == MotionEvent.ACTION_UP || action == MotionEvent.ACTION_CANCEL);
                            return true;
                        }
                    }
                    try {
                        return method.invoke(original, args);
                    } catch (InvocationTargetException e) {
                        throw e.getCause();
                    }
                }
            }
        );
        window.setCallback(proxy);
    }
}
