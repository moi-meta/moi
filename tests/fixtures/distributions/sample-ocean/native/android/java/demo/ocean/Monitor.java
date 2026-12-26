package demo.ocean;

import android.app.Activity;
import org.moi.scheme.MoiService;

public final class Monitor implements MoiService {
    private Channel channel;
    private Activity activity;
    private final java.util.concurrent.ExecutorService worker =
        java.util.concurrent.Executors.newSingleThreadExecutor();
    private Request detached;
    public void command(String name, byte[] bytes, Request reply) {
        switch (name) {
            case "echo":
                worker.execute(() -> {
                    reply.succeed(bytes);
                    if (reply.succeed(bytes)) throw new AssertionError("duplicate completion");
                });
                break;
            case "wait": break;
            case "detach": detached = reply; break;
            default: throw new IllegalArgumentException();
        }
    }
    public void cancel(long token) { android.util.Log.i("moi", "interrupt " + token); }
    public void attach(Activity owner, Channel sink) { activity = owner; channel = sink; }
    public void update(String value, boolean rtl) { channel.emit("configure", value); }
    public void pause() { channel.emit("pause", ""); }
    public void resume() {
        channel.emit("resume", "");
        if (android.os.Build.VERSION.SDK_INT >= 30) {
            channel.onUi(() -> {
                int mode = activity.getWindow().getAttributes().softInputMode;
                android.util.Log.i("moi", "IME adjust " + (mode & 0xf0));
            });
        }
    }
    public void close() {
        worker.shutdownNow();
        if (detached != null && (detached.active() || detached.succeed(new byte[0])))
            throw new AssertionError("late completion");
        if (channel.alive() || channel.emit("late", "")) throw new AssertionError("live after close");
        android.util.Log.i("moi", "service closed");
    }
}
