package io.sdvg.pocket.jvmprobe;
import android.app.Activity;
import android.content.Intent;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.os.SystemClock;
import android.view.Gravity;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.TextView;
import android.widget.Toast;
import java.io.File;
import java.nio.file.Files;
public final class MainActivity extends Activity {
    private final Handler h=new Handler(Looper.getMainLooper());
    private TextView status; private Button start;
    private static final long LIMIT_MS=100000;
    private long started;
    private String last="Ожидание";
    @Override public void onCreate(Bundle b) {
        super.onCreate(b);
        LinearLayout l=new LinearLayout(this);
        l.setOrientation(LinearLayout.VERTICAL); l.setGravity(Gravity.CENTER_HORIZONTAL);
        int p=(int)(24*getResources().getDisplayMetrics().density); l.setPadding(p,p*2,p,p);
        TextView title=new TextView(this); title.setText("Проверка Java"); title.setTextSize(27);
        l.addView(title);
        TextView why=new TextView(this); why.setText("Офлайн-тест Java 21 на этом планшете. Minecraft не входит.");
        why.setTextSize(17); why.setPadding(0,p,0,p); l.addView(why);
        start=new Button(this); start.setText("Проверить Java"); l.addView(start);
        status=new TextView(this); status.setTextSize(17); status.setPadding(0,p,0,p);
        status.setText("Нажми «Проверить Java»."); l.addView(status);
        Button copy=new Button(this); copy.setText("Копировать результат");
        copy.setOnClickListener(v -> {
            android.content.ClipboardManager c=getSystemService(android.content.ClipboardManager.class);
            if(c!=null)c.setPrimaryClip(android.content.ClipData.newPlainText("Java", last));
            Toast.makeText(this,"Результат скопирован",Toast.LENGTH_SHORT).show();
        });
        l.addView(copy); setContentView(l);
        start.setOnClickListener(v -> {
            try {
                Files.deleteIfExists(new File(getFilesDir(),"stage").toPath());
                Files.deleteIfExists(new File(getFilesDir(),"result").toPath());
                started=SystemClock.elapsedRealtime(); start.setEnabled(false); show("Подготовка Java 21…");
                startService(new Intent(this,VmService.class)); h.post(poll);
            } catch(Exception e) { finishTest("Не удалось запустить проверку (код START)."); }
        });
        if(b!=null && b.getLong("started")>0) {
            started=b.getLong("started"); start.setEnabled(false); h.post(poll);
        }
    }
    private final Runnable poll=new Runnable(){
        public void run(){
            String result=read("result");
            if(result!=null){finishTest(result);return;}
            if(SystemClock.elapsedRealtime()-started>LIMIT_MS) {
                String stage=read("stage");
                finishTest("Java не завершила тест. Этап: "+("JVM".equals(stage)?"запуск Java (JVM)":"подготовка (PREP)"));return;
            }
            if("JVM".equals(read("stage")))show("Запускается Java 21…");
            h.postDelayed(this,450);
        }
    };
    private String read(String name) {
        try{return new String(Files.readAllBytes(new File(getFilesDir(),name).toPath()),java.nio.charset.StandardCharsets.UTF_8);}
        catch(Exception ignored){return null;}
    }
    private void show(String text){last=text;status.setText(text);}
    private void finishTest(String result){started=0;show(result);start.setEnabled(true);}
    @Override protected void onSaveInstanceState(Bundle b){super.onSaveInstanceState(b);b.putLong("started",started);}
    @Override protected void onDestroy(){h.removeCallbacks(poll);super.onDestroy();}
}