package io.sdvg.pocket.preview;

import android.app.Activity;
import android.content.SharedPreferences;
import android.graphics.Color;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.os.Build;
import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.view.WindowInsets;
import android.widget.Button;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

public final class PreviewActivity extends Activity {
    private boolean dark;
    private SharedPreferences prefs;
    private int bg, ink, muted, line, card, action, actionText;

    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        prefs = getSharedPreferences("appearance", MODE_PRIVATE);
        dark = prefs.getBoolean("dark", false);
        show(false);
    }
    private int px(float dp) { return Math.round(dp * getResources().getDisplayMetrics().density); }
    private int c(String value) { return Color.parseColor(value); }

    private GradientDrawable surface(int fill, int border, int radius) {
        GradientDrawable d = new GradientDrawable();
        d.setColor(fill);
        d.setCornerRadius(px(radius));
        if (border != 0) d.setStroke(px(1), border);
        return d;
    }
    private TextView text(String value, int size, int color, boolean bold) {
        TextView v = new TextView(this);
        v.setText(value);
        v.setTextSize(size);
        v.setTextColor(color);
        v.setLineSpacing(px(3), 1f);
        v.setTypeface(Typeface.create("sans-serif", bold ? Typeface.BOLD : Typeface.NORMAL));
        return v;
    }
    private void add(LinearLayout parent, View v, int margin, int height) {
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(-1, height < 0 ? height : px(height));
        lp.topMargin = px(margin);
        parent.addView(v, lp);
    }
    private Button button(String value, boolean primary) {
        Button b = new Button(this);
        b.setAllCaps(false);
        b.setText(value);
        b.setTextSize(15);
        b.setTextColor(primary ? actionText : ink);
        b.setMinHeight(px(48));
        b.setBackground(surface(primary ? action : card, primary ? 0 : line, 16));
        return b;
    }
    private void show(boolean details) {
        bg = c(dark ? "#17191D" : "#F2F1EE");
        ink = c(dark ? "#F5F2EC" : "#222629");
        muted = c(dark ? "#C3BEB6" : "#595F64");
        card = c(dark ? "#24272E" : "#FFFFFF");
        line = c(dark ? "#454A54" : "#DAD9D6");
        action = c(dark ? "#EBD0B1" : "#283335");
        actionText = c(dark ? "#23201D" : "#FFFFFF");
        getWindow().getDecorView().setSystemUiVisibility(dark ? 0 : View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR);
        if (Build.VERSION.SDK_INT < 35) {
            getWindow().setStatusBarColor(bg);
            getWindow().setNavigationBarColor(bg);
        }
        ScrollView scroll = new ScrollView(this);
        scroll.setFillViewport(true);
        scroll.setBackgroundColor(bg);
        scroll.setOnApplyWindowInsetsListener((view, insets) -> {
            if (Build.VERSION.SDK_INT >= 30) {
                android.graphics.Insets bars = insets.getInsets(WindowInsets.Type.systemBars() | WindowInsets.Type.displayCutout());
                view.setPadding(bars.left, bars.top, bars.right, bars.bottom);
            } else {
                view.setPadding(insets.getSystemWindowInsetLeft(), insets.getSystemWindowInsetTop(),
                    insets.getSystemWindowInsetRight(), insets.getSystemWindowInsetBottom());
            }
            return insets;
        });
        FrameLayout frame = new FrameLayout(this);
        scroll.addView(frame);
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setPadding(px(22), px(22), px(22), px(24));
        int width = Math.min(getResources().getDisplayMetrics().widthPixels, px(640));
        FrameLayout.LayoutParams body = new FrameLayout.LayoutParams(width, -2, Gravity.TOP | Gravity.CENTER_HORIZONTAL);
        frame.addView(root, body);

        add(root, text("SDVG  /  POCKET", 14, muted, true), 0, -2);
        add(root, text(details ? "Что в этой версии" : "Minecraft Java\nна планшете", 34, ink, true), 14, -2);
        add(root, text("ДЕМО ИНТЕРФЕЙСА  ·  0.1", 13, muted, true), 12, -2);

        LinearLayout panel = new LinearLayout(this);
        panel.setOrientation(LinearLayout.VERTICAL);
        panel.setPadding(px(20), px(16), px(20), px(18));
        panel.setBackground(surface(card, line, 22));
        add(root, panel, 24, -2);
        add(panel, text(details ? "Работает сейчас" : "Твоя библиотека", 22, ink, true), 0, -2);
        add(panel, text(details
            ? "Переключение тем, удобный экран для телефона и планшета, отдельная страница проекта. Движок Minecraft, вход и игровые файлы не входят в этот APK."
            : "Здесь будут сборки и настройки Java. В этой демоверсии можно посмотреть оформление, но нельзя войти в аккаунт или запустить игру.", 16, muted, false), 8, -2);

        Button detail = button(details ? "Назад" : "Что можно попробовать", true);
        detail.setOnClickListener(v -> show(!details));
        add(root, detail, 18, 50);

        Button theme = button(dark ? "Включить светлую тему" : "Включить тёмную тему", false);
        theme.setOnClickListener(v -> {
            dark = !dark;
            prefs.edit().putBoolean("dark", dark).apply();
            show(details);
        });
        add(root, theme, 10, 50);
        add(root, text("Не связан с Mojang или Microsoft.", 13, muted, false), 18, -2);
        setContentView(scroll);
        scroll.requestApplyInsets();
    }
}
