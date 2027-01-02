package io.sdvg.pocket.jvmprobe;
import android.app.Service;
import android.content.Intent;
import android.os.IBinder;
import java.io.BufferedInputStream;
import java.io.File;
import java.io.FileOutputStream;
import java.nio.file.Files;
import java.nio.file.StandardCopyOption;
import java.util.zip.ZipInputStream;
import java.nio.charset.StandardCharsets;
public final class VmService extends Service {
    private boolean running;
    @Override public IBinder onBind(Intent intent){return null;}
    @Override public int onStartCommand(Intent intent,int flags,int id){
        if(!running){running=true;new Thread(this::test,"SdvgJvmProbe").start();}
        return START_NOT_STICKY;
    }
    private void test(){
        try{
            put("stage","PREP");
            File home=new File(getFilesDir(),"java21");
            File done=new File(home,".prepared");
            if(!done.isFile()){
                if(!home.isDirectory()&&!home.mkdirs())throw new java.io.IOException();
                String scope=home.getCanonicalPath()+File.separator;
                long expanded=0;
                try(ZipInputStream zip=new ZipInputStream(new BufferedInputStream(getAssets().open("java21.zip")))){
                    byte[] buf=new byte[32768];
                    for(java.util.zip.ZipEntry e;(e=zip.getNextEntry())!=null;){
                        File f=new File(home,e.getName());
                        if(!f.getCanonicalPath().startsWith(scope))throw new java.io.IOException();
                        if(e.isDirectory()){if(!f.isDirectory()&&!f.mkdirs())throw new java.io.IOException();continue;}
                        File parent=f.getParentFile();
                        if(!parent.isDirectory()&&!parent.mkdirs())throw new java.io.IOException();
                        try(FileOutputStream dst=new FileOutputStream(f)){
                            int n;while((n=zip.read(buf))!=-1){expanded+=n;if(expanded>500_000_000L)throw new java.io.IOException();dst.write(buf,0,n);}
                        }
                    }
                }
                if(!new File(home,"lib/server/libjvm.so").isFile()||!done.createNewFile())throw new java.io.IOException();
            }
            File jar=new File(getFilesDir(),"check.jar");
            try(java.io.InputStream in=getAssets().open("check.jar")){
                Files.copy(in,jar.toPath(),StandardCopyOption.REPLACE_EXISTING);
            }
            System.loadLibrary("pocketprobe");
            put("stage","JVM");
            int code=runVm(home.getPath(),jar.getPath(),getFilesDir().getPath());
            put("result",code==0?"Java 21 запустилась. Тест выполнен (ARM64).":"Java не прошла тест (код JVM-"+code+").");
        }catch(Exception|LinkageError failure){
            try{put("result","Не удалось подготовить проверку (код PREP).");}catch(Exception ignored){}
        }finally{
            android.os.Process.killProcess(android.os.Process.myPid());
        }
    }
    private void put(String name,String value)throws Exception{
        File temp=new File(getFilesDir(),name+".tmp");
        Files.write(temp.toPath(),value.getBytes(StandardCharsets.UTF_8));
        Files.move(temp.toPath(),new File(getFilesDir(),name).toPath(),StandardCopyOption.REPLACE_EXISTING);
    }
    private static native int runVm(String home,String jar,String files);
}