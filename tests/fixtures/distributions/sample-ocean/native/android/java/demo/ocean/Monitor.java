package demo.ocean;

import android.app.Activity;
import org.moi.scheme.MoiService;

public final class Monitor implements MoiService {
    private Channel channel;
    public void attach(Activity owner, Channel sink) { channel = sink; }
    public void update(String value, boolean rtl) { channel.emit("configure", value); }
    public void pause() { channel.emit("pause", ""); }
    public void resume() { channel.emit("resume", ""); }
    public void close() {
        if (channel.alive() || channel.emit("late", "")) throw new AssertionError("live after close");
        android.util.Log.i("moi", "service closed");
    }
}
