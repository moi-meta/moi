package org.moi.scheme;

import android.app.Activity;
import android.view.View;

/** A keyed provider with a channel and Activity lifetime, without a View. */
public interface MoiService extends MoiView {
    /** Complete once, from any thread. Arguments and results are independent byte copies. */
    interface Request {
        long id();
        boolean active();
        boolean succeed(byte[] result);
        boolean fail(String message);
    }
    /** Runs on the UI thread. Hand long operations to a bounded worker. */
    default void command(String name, byte[] data, Request reply) {
        reply.fail("Unsupported service command");
    }
    /** Best effort interruption after timeout, cancellation or disposal, on the UI thread. */
    default void cancel(long id) {}
    void attach(Activity activity, Channel channel);
    @Override default View mount(Activity owner, Channel channel) {
        throw new IllegalStateException("Use view/native-service for this provider");
    }
}
