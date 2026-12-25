package org.moi.scheme;

import android.app.Activity;
import android.view.View;

/** A keyed provider with a channel and Activity lifetime, without a View. */
public interface MoiService extends MoiView {
    void attach(Activity activity, Channel channel);
    @Override default View mount(Activity owner, Channel channel) {
        throw new IllegalStateException("Use view/native-service for this provider");
    }
}
