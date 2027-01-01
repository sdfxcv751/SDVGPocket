package io.sdvg.pocket.preview.lite;

import android.app.Activity;
import android.app.ActivityManager;
import android.content.Context;
import android.content.ClipData;
import android.content.ClipboardManager;
import android.content.pm.ConfigurationInfo;
import android.os.StatFs;
import android.text.format.Formatter;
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
import android.widget.Toast;

public final class PreviewActivity extends Activity {
    private static final int HOME = 0, DETAILS = 1, DEVICE = 2, PLAN = 3;
    private int page = HOME;
    private boolean dark;
    private SharedPreferences prefs;
    private int bg, ink, muted, line, card, action, actionText;
    private static final class Reading {
        final DeviceSnapshot device;
        final boolean lowRam, underPressure;
        final long availableBytes;
        Reading(DeviceSnapshot device, boolean lowRam, boolean underPressure, long availableBytes) {
            this.device = device;
            this.lowRam = lowRam;
            this.underPressure = underPressure;
            this.availableBytes = availableBytes;
        }
    }

    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        prefs = getSharedPreferences("appearance", MODE_PRIVATE);
        dark = prefs.getBoolean("dark", false);
        page = state == null ? HOME : state.getInt("page", HOME);
        show(page);
    }
    @Override protected void onSaveInstanceState(Bundle state) {
        state.putInt("page", page);
        super.onSaveInstanceState(state);
    }
    @Override public void onBackPressed() {
        if (page == HOME) super.onBackPressed();
        else show(HOME);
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
        b.setMinHeight(px(50));
        b.setPadding(px(12), px(10), px(12), px(10));
        b.setBackground(surface(primary ? action : card, primary ? 0 : line, 16));
        return b;
    }
    private Reading readDevice() {
        long memory = -1, available = -1;
        boolean lowRam = false, underPressure = false;
        int graphics = 0;
        ActivityManager manager = (ActivityManager) getSystemService(Context.ACTIVITY_SERVICE);
        if (manager != null) {
            ActivityManager.MemoryInfo info = new ActivityManager.MemoryInfo();
            manager.getMemoryInfo(info);
            memory = info.totalMem;
            available = info.availMem;
            lowRam = manager.isLowRamDevice();
            underPressure = info.lowMemory;
            ConfigurationInfo config = manager.getDeviceConfigurationInfo();
            if (config != null) graphics = config.reqGlEsVersion;
        }
        long space = -1;
        try {
            space = new StatFs(getFilesDir().getAbsolutePath()).getAvailableBytes();
        } catch (IllegalArgumentException | SecurityException ignored) {
            // Some Android environments do not expose this capability.
        }
        return new Reading(new DeviceSnapshot(Build.VERSION.SDK_INT, Build.SUPPORTED_ABIS, memory, space, graphics), lowRam, underPressure, available);
    }

    private String sizeLabel(long bytes) {
        return bytes < 0 ? "Не удалось определить" : Formatter.formatShortFileSize(this, bytes);
    }

    private String baselineMessage(DeviceSnapshot snapshot) {
        switch (snapshot.baseline()) {
            case ANDROID_TOO_OLD: return "Нужен Android 8 или новее";
            case ABI_UNKNOWN: return "Архитектура не определена";
            case NEEDS_ARM64: return "Для игрового движка нужна ARM64";
            case GLES_UNKNOWN: return "OpenGL ES не определён";
            case NEEDS_GLES3: return "Нужен OpenGL ES 3.0 или новее";
            default: return "Базовые условия совпали";
        }
    }

    private void metric(LinearLayout panel, String title, String value) {
        add(panel, text(title, 14, muted, false), 12, -2);
        add(panel, text(value, 16, ink, true), 1, -2);
    }

    private void modeButton(LinearLayout root, String label, LaunchPlan.Mode next, LaunchPlan.Mode selected) {
        Button b = button(label, next == selected);
        b.setSelected(next == selected);
        b.setOnClickListener(v -> {
            prefs.edit().putString("performance-mode", next.name()).apply();
            show(PLAN);
        });
        add(root, b, 8, -2);
    }

    private void show(int target) {
        page = target;
        boolean details = target == DETAILS, device = target == DEVICE, planPage = target == PLAN;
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
        LinearLayout root = new LinearLayout(this) {
            @Override protected void onMeasure(int widthSpec, int heightSpec) {
                int available = View.MeasureSpec.getSize(widthSpec);
                int max = px(640);
                if (View.MeasureSpec.getMode(widthSpec) != View.MeasureSpec.UNSPECIFIED && available > max) {
                    widthSpec = View.MeasureSpec.makeMeasureSpec(max, View.MeasureSpec.EXACTLY);
                }
                super.onMeasure(widthSpec, heightSpec);
            }
        };
        root.setOrientation(LinearLayout.VERTICAL);
        root.setPadding(px(22), px(22), px(22), px(24));
        FrameLayout.LayoutParams body = new FrameLayout.LayoutParams(-1, -2, Gravity.TOP | Gravity.CENTER_HORIZONTAL);
        frame.addView(root, body);

        add(root, text("SDVG  /  POCKET", 14, muted, true), 0, -2);
        TextView heading = text(planPage ? "Профили производительности" : device ? "Проверка устройства" : details ? "Что в этой версии" : "Minecraft Java\nна планшете", 32, ink, true);
        if (Build.VERSION.SDK_INT >= 28) heading.setAccessibilityHeading(true);
        add(root, heading, 14, -2);
        add(root, text("ДЕМО ИНТЕРФЕЙСА  ·  0.3", 13, muted, true), 12, -2);

        LinearLayout panel = new LinearLayout(this);
        panel.setOrientation(LinearLayout.VERTICAL);
        panel.setPadding(px(20), px(16), px(20), px(18));
        panel.setBackground(surface(card, line, 22));
        add(root, panel, 24, -2);
        if (device) {
            Reading reading = readDevice();
            DeviceSnapshot snapshot = reading.device;
            add(panel, text(baselineMessage(snapshot), 21, ink, true), 0, -2);
            add(panel, text("Это только характеристики. Они не гарантируют запуск Minecraft или определённый FPS. Данные не отправляются.", 15, muted, false), 7, -2);
            metric(panel, "Android", Build.VERSION.RELEASE + " · API " + snapshot.api);
            metric(panel, "Архитектура", snapshot.abis.length == 0 ? "Не удалось определить" : String.join(", ", snapshot.abis));
            metric(panel, "ОЗУ устройства", sizeLabel(snapshot.totalMemoryBytes));
            metric(panel, "ОЗУ доступно сейчас", sizeLabel(reading.availableBytes));
            metric(panel, "Свободно во внутренней памяти", sizeLabel(snapshot.freeSpaceBytes));
            metric(panel, "OpenGL ES", snapshot.glesMajor() == 0 ? "Не удалось определить" : snapshot.glesMajor() + "." + snapshot.glesMinor());

            Button refresh = button("Обновить показатели", true);
            refresh.setOnClickListener(v -> show(DEVICE));
            add(root, refresh, 18, -2);
        } else if (planPage) {
            Reading reading = readDevice();
            LaunchPlan.Mode chosen = LaunchPlan.parse(prefs.getString("performance-mode", "AUTO"));
            LaunchPlan profile = LaunchPlan.recommend(chosen, reading.device, reading.lowRam,
                                                     reading.availableBytes, reading.underPressure);
            String selection = chosen == LaunchPlan.Mode.AUTO ? "Авто" :
                       chosen == LaunchPlan.Mode.LITE ? "Лёгкий" : "Сбалансированный";
            String recommended = profile.suggested == LaunchPlan.Mode.LITE ? "Лёгкий" : "Сбалансированный";
            String heap = profile.heapMiB == 0 ? "Не выбирать автоматически" : "До " + profile.heapMiB + " МиБ";
            String settings = profile.values();
            add(panel, text("Выбрано: " + selection, 21, ink, true), 0, -2);
            add(panel, text("Подбор: " + recommended, 16, ink, true), 4, -2);
            add(panel, text(settings, 15, muted, false), 6, -2);
            metric(panel, "Лимит памяти Java", heap);
            add(panel, text(profile.pixelBudgetPercent() + "% пикселей от масштаба 100%. Это расчёт, не замер FPS.", 14, muted, false), 6, -2);
            if (chosen == LaunchPlan.Mode.BALANCED && profile.constrained) {
                add(panel, text("Для этого устройства или текущей загрузки лучше начать с лёгкого профиля.", 14, muted, false), 8, -2);
            }
            if (profile.storageCaution) {
                add(panel, text("Проверь свободное место перед установкой: меньше 4 ГиБ или размер не определён.", 14, muted, false), 8, -2);
            }
            add(panel, text("Настройки только сохраняются в демо. Они не запускают и не изменяют Minecraft.", 14, muted, false), 8, -2);
            modeButton(root, "Выбрать авто", LaunchPlan.Mode.AUTO, chosen);
            modeButton(root, "Выбрать лёгкий", LaunchPlan.Mode.LITE, chosen);
            modeButton(root, "Выбрать сбалансированный", LaunchPlan.Mode.BALANCED, chosen);
            Button copy = button("Скопировать настройки", false);
            copy.setOnClickListener(v -> {
                ClipboardManager clipboard = (ClipboardManager) getSystemService(Context.CLIPBOARD_SERVICE);
                if (clipboard != null) {
                    clipboard.setPrimaryClip(ClipData.newPlainText("SDVG Pocket", settings + "\nЛимит памяти Java: " + heap));
                    if (Build.VERSION.SDK_INT < 33) Toast.makeText(this, "Настройки скопированы", Toast.LENGTH_SHORT).show();
                }
            });
            add(root, copy, 10, -2);
        } else {
            add(panel, text(details ? "Работает сейчас" : "Твоя библиотека", 22, ink, true), 0, -2);
            add(panel, text(details
                ? "Можно подобрать профиль под устройство, сменить тему и посмотреть характеристики. Игровых файлов, движка и входа в аккаунт нет."
                : "Подбери настройки под свой планшет. Это демо: игра и вход в аккаунт недоступны.", 16, muted, false), 8, -2);
            Button plan = button("Подобрать настройки", true);
            plan.setOnClickListener(v -> show(PLAN));
            add(root, plan, 14, -2);
            Button check = button("Проверить устройство", false);
            check.setOnClickListener(v -> show(DEVICE));
            add(root, check, 18, -2);
        }

        Button detail = button(device || details || planPage ? "Назад" : "Что входит в демо", false);
        detail.setOnClickListener(v -> show(device || details || planPage ? HOME : DETAILS));
        add(root, detail, 10, -2);

        Button theme = button(dark ? "Включить светлую тему" : "Включить тёмную тему", false);
        theme.setOnClickListener(v -> {
            dark = !dark;
            prefs.edit().putBoolean("dark", dark).apply();
            show(target);
        });
        add(root, theme, 10, -2);
        add(root, text("Не связан с Mojang или Microsoft.", 13, muted, false), 18, -2);
        setContentView(scroll);
        scroll.requestApplyInsets();
    }
}
