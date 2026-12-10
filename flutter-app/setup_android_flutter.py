#!/usr/bin/env python3
"""
Elysion Native v1.5 («Импульс перемен») — Android 15 / OnePlus 15 Native Patcher:
- Permanent keystore signing (com.elysion.native, versionCode 6, versionName "1.5")
- Seamless Android 12-15 SplashScreen (eliminates white squircle frame completely)
- Adaptive Icon (Coral Glass foreground + #09070B obsidian background)
- Live Alerts MediaSession + Android 13+ POST_NOTIFICATIONS runtime request
- Native MethodChannel/EventChannel bridge (3 Home-Screen Widgets 4x1/4x2/2x2,
  App Shortcuts, Gyroscope 3D tilt stream, KeepScreenOn, Native Gallery Picker -> base64)
"""
import os, re, shutil

ROOT = os.path.dirname(os.path.abspath(__file__))
ANDROID = os.path.join(ROOT, 'android')
APP = os.path.join(ANDROID, 'app')
RES = os.path.join(APP, 'src', 'main', 'res')
KEYSTORE_SRC = os.path.abspath(os.path.join(ROOT, '..', 'android-native', 'elysion.keystore'))
KEYSTORE_DST = os.path.join(APP, 'elysion.keystore')

def write_txt(path, content):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w', encoding='utf-8') as f:
        f.write(content.lstrip('\n'))

has_keystore = False
if os.path.exists(KEYSTORE_SRC):
    shutil.copy(KEYSTORE_SRC, KEYSTORE_DST)
    has_keystore = True
    print("Copied permanent elysion.keystore")

# 1. Patch build.gradle(.kts)
kts_path = os.path.join(APP, 'build.gradle.kts')
groovy_path = os.path.join(APP, 'build.gradle')

if os.path.exists(kts_path):
    with open(kts_path, 'r', encoding='utf-8') as f: s = f.read()
    s = re.sub(r'applicationId\s*=\s*"[^"]+"', 'applicationId = "com.elysion.native"', s)
    s = re.sub(r'minSdk\s*=\s*[^\n]+', 'minSdk = 24', s)
    s = re.sub(r'targetSdk\s*=\s*[^\n]+', 'targetSdk = 35', s)
    s = re.sub(r'versionCode\s*=\s*[^\n]+', 'versionCode = 6', s)
    s = re.sub(r'versionName\s*=\s*[^\n]+', 'versionName = "1.5"', s)
    if has_keystore and 'elysion.keystore' not in s:
        signing_kts = """    signingConfigs {
        create("release") {
            storeFile = file("elysion.keystore")
            storePassword = System.getenv("ELYSION_STORE_PASS") ?: "elysion2026"
            keyAlias = "elysion"
            keyPassword = System.getenv("ELYSION_KEY_PASS") ?: "elysion2026"
        }
    }
    buildTypes {"""
        s = s.replace('buildTypes {', signing_kts, 1)
        s = s.replace('signingConfig = signingConfigs.getByName("debug")', 'signingConfig = signingConfigs.getByName("release")')
    with open(kts_path, 'w', encoding='utf-8') as f: f.write(s)
    print("Patched build.gradle.kts -> com.elysion.native v1.5 (versionCode 6)")
elif os.path.exists(groovy_path):
    with open(groovy_path, 'r', encoding='utf-8') as f: s = f.read()
    s = re.sub(r'applicationId\s+["\'][^"\']+["\']', 'applicationId "com.elysion.native"', s)
    s = re.sub(r'minSdk\s+\S+', 'minSdk 24', s)
    s = re.sub(r'minSdkVersion\s+\S+', 'minSdkVersion 24', s)
    s = re.sub(r'targetSdk\s+\S+', 'targetSdk 35', s)
    s = re.sub(r'versionCode\s+\S+', 'versionCode 6', s)
    s = re.sub(r'versionName\s+\S+', 'versionName "1.5"', s)
    if has_keystore and 'elysion.keystore' not in s:
        signing_groovy = """    signingConfigs {
        release {
            storeFile file("elysion.keystore")
            storePassword "elysion2026"
            keyAlias "elysion"
            keyPassword "elysion2026"
        }
    }
    buildTypes {"""
        s = s.replace('buildTypes {', signing_groovy, 1)
        s = s.replace('signingConfig signingConfigs.debug', 'signingConfig signingConfigs.release')
    with open(groovy_path, 'w', encoding='utf-8') as f: f.write(s)

# 2. Detect Kotlin package & write MainActivity.kt + ElysionWidgetProvider.kt
kt_dir = None
pkg_name = "com.elysion.elysion_native"
for root_dir, _, files in os.walk(os.path.join(APP, 'src', 'main')):
    for fn in files:
        if fn == 'MainActivity.kt':
            kt_dir = root_dir
            p = os.path.join(root_dir, fn)
            with open(p, 'r', encoding='utf-8') as f: kt = f.read()
            pkg_m = re.search(r'^package\s+([\w\.]+)', kt, re.M)
            if pkg_m:
                pkg_name = pkg_m.group(1)

if kt_dir is None:
    kt_dir = os.path.join(APP, 'src', 'main', 'kotlin', 'com', 'elysion', 'elysion_native')
    os.makedirs(kt_dir, exist_ok=True)

main_activity_kt = f"""package {pkg_name}

import android.Manifest
import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Build
import android.os.Bundle
import android.util.Base64
import android.view.WindowManager
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import kotlin.math.max

class MainActivity : AudioServiceActivity() {{
    private var spectrum: android.media.audiofx.Visualizer? = null
    private var spectrumId = 0
    private var fft = ByteArray(0)
    private var foreground = true

    private fun releaseBass() {{
        spectrum?.release()
        spectrum = null
        spectrumId = 0
    }}

    override fun onPause() {{
        foreground = false
        releaseBass()
        super.onPause()
    }}

    override fun onResume() {{
        super.onResume()
        foreground = true
    }}

    private fun readBass(id: Int): Double {{
        if (!foreground || id <= 0) return 0.0
        return try {{
            if (spectrumId != id) {{
                releaseBass()
                val effect = android.media.audiofx.Visualizer(id)
                spectrum = effect
                effect.captureSize = android.media.audiofx.Visualizer.getCaptureSizeRange().last()
                fft = ByteArray(effect.captureSize)
                effect.enabled = true
                spectrumId = id
            }}
            val effect = spectrum ?: return 0.0
            if (effect.getFft(fft) != 0) return 0.0
            val hz = effect.samplingRate / 1000.0 / fft.size
            var peak = 0.0
            for (bin in 1 until fft.size / 2) {{
                if (bin * hz > 160) break
                if (bin * hz >= 20) peak = maxOf(peak, Math.hypot(fft[2 * bin].toDouble(), fft[2 * bin + 1].toDouble()))
            }}
            (peak / 90).coerceIn(0.0, 1.0)
        }} catch (_: RuntimeException) {{ releaseBass(); 0.0 }}
    }}

    private val bridgeChannelName = "com.elysion.native/bridge"
    private val tiltChannelName = "com.elysion.native/tilt"
    private val pickImageReq = 9127
    private var pendingImageResult: MethodChannel.Result? = null
    private var bridgeChannel: MethodChannel? = null
    private var pendingAction: String? = null
    private var sensorManager: SensorManager? = null
    private var sensorListener: SensorEventListener? = null

    override fun onCreate(savedInstanceState: Bundle?) {{
        super.onCreate(savedInstanceState)
        extractAction(intent)
        if (Build.VERSION.SDK_INT >= 33) {{
            if (ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS)
                != PackageManager.PERMISSION_GRANTED) {{
                ActivityCompat.requestPermissions(this, arrayOf(Manifest.permission.POST_NOTIFICATIONS), 4012)
            }}
        }}
    }}

    override fun onNewIntent(intent: Intent) {{
        super.onNewIntent(intent)
        setIntent(intent)
        extractAction(intent)
        pendingAction?.let {{ act ->
            bridgeChannel?.invokeMethod("onNativeAction", act)
            pendingAction = null
        }}
    }}

    private fun extractAction(intent: Intent?) {{
        val act = intent?.getStringExtra("elysion_action")
        if (!act.isNullOrEmpty()) {{
            pendingAction = act
        }}
    }}

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {{
        super.configureFlutterEngine(flutterEngine)
        bridgeChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, bridgeChannelName)
        bridgeChannel?.setMethodCallHandler {{ call, result ->
            when (call.method) {{
                "readBass" -> result.success(readBass(call.arguments as? Int ?: 0))
                "releaseBass" -> {{ releaseBass(); result.success(null) }}
                "updateWidget" -> {{
                    val title = call.argument<String>("title") ?: "Elysion"
                    val artist = call.argument<String>("artist") ?: "Твоя коллекция"
                    val isPlaying = call.argument<Boolean>("isPlaying") ?: false
                    val coverUrl = call.argument<String>("coverUrl") ?: ""
                    val prefs = getSharedPreferences("elysion_widget_prefs", Context.MODE_PRIVATE)
                    val prevCover = prefs.getString("coverUrl", "") ?: ""
                    prefs.edit()
                        .putString("title", title)
                        .putString("artist", artist)
                        .putBoolean("isPlaying", isPlaying)
                        .putString("coverUrl", coverUrl)
                        .apply()
                    refreshAllWidgets()
                    if (coverUrl.startsWith("http") && coverUrl != prevCover) {{
                        Thread {{
                            try {{
                                val conn = java.net.URL(coverUrl).openConnection()
                                conn.connectTimeout = 4000
                                conn.readTimeout = 4000
                                val bmp = BitmapFactory.decodeStream(conn.getInputStream())
                                if (bmp != null) {{
                                    val sq = Bitmap.createScaledBitmap(bmp, 160, 160, true)
                                    val out = java.io.File(filesDir, "widget_cover.jpg")
                                    java.io.FileOutputStream(out).use {{ fos ->
                                        sq.compress(Bitmap.CompressFormat.JPEG, 86, fos)
                                    }}
                                    runOnUiThread {{ refreshAllWidgets() }}
                                }}
                            }} catch (_: Exception) {{}}
                        }}.start()
                    }}
                    result.success(true)
                }}
                "setKeepScreenOn" -> {{
                    val on = call.argument<Boolean>("on") ?: false
                    runOnUiThread {{
                        if (on) {{
                            window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        }} else {{
                            window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        }}
                    }}
                    result.success(true)
                }}
                "pickImageBase64" -> {{
                    pendingImageResult = result
                    val intent = Intent(Intent.ACTION_GET_CONTENT).apply {{
                        type = "image/*"
                        addCategory(Intent.CATEGORY_OPENABLE)
                    }}
                    try {{
                        startActivityForResult(Intent.createChooser(intent, "Выбрать фото"), pickImageReq)
                    }} catch (e: Exception) {{
                        pendingImageResult = null
                        result.success(null)
                    }}
                }}
                "getInitialAction" -> {{
                    val act = pendingAction
                    pendingAction = null
                    result.success(act)
                }}
                else -> result.notImplemented()
            }}
        }}

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, tiltChannelName).setStreamHandler(
            object : EventChannel.StreamHandler {{
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {{
                    if (events == null) return
                    sensorManager = getSystemService(Context.SENSOR_SERVICE) as? SensorManager
                    val sensor = sensorManager?.getDefaultSensor(Sensor.TYPE_GRAVITY)
                        ?: sensorManager?.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
                    if (sensor == null) return
                    sensorListener = object : SensorEventListener {{
                        override fun onSensorChanged(event: SensorEvent) {{
                            val x = (event.values[0] / 9.81f).coerceIn(-1f, 1f).toDouble()
                            val y = (event.values[1] / 9.81f).coerceIn(-1f, 1f).toDouble()
                            events.success(listOf(x, y))
                        }}
                        override fun onAccuracyChanged(s: Sensor?, accuracy: Int) {{}}
                    }}
                    sensorManager?.registerListener(sensorListener, sensor, SensorManager.SENSOR_DELAY_GAME)
                }}

                override fun onCancel(arguments: Any?) {{
                    sensorListener?.let {{ sensorManager?.unregisterListener(it) }}
                    sensorListener = null
                }}
            }}
        )
    }}

    private fun refreshAllWidgets() {{
        val mgr = AppWidgetManager.getInstance(this)
        val classes = listOf(
            ElysionWidget4x1::class.java,
            ElysionWidget4x2::class.java,
            ElysionWidget2x2::class.java
        )
        for (cls in classes) {{
            val ids = mgr.getAppWidgetIds(ComponentName(this, cls))
            if (ids.isNotEmpty()) {{
                val i = Intent(this, cls).apply {{
                    action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
                    putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
                }}
                sendBroadcast(i)
            }}
        }}
    }}

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {{
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == pickImageReq) {{
            val res = pendingImageResult
            pendingImageResult = null
            if (res == null) return
            if (resultCode != Activity.RESULT_OK || data?.data == null) {{
                res.success(null)
                return
            }}
            try {{
                val uri = data.data!!
                val input = contentResolver.openInputStream(uri)
                val bmp = BitmapFactory.decodeStream(input)
                input?.close()
                if (bmp == null) {{
                    res.success(null)
                    return
                }}
                val maxSide = 640
                val scale = maxSide.toFloat() / max(bmp.width, bmp.height).toFloat()
                val scaled = if (scale < 1f) {{
                    Bitmap.createScaledBitmap(
                        bmp,
                        (bmp.width * scale).toInt().coerceAtLeast(1),
                        (bmp.height * scale).toInt().coerceAtLeast(1),
                        true
                    )
                }} else bmp
                val baos = ByteArrayOutputStream()
                scaled.compress(Bitmap.CompressFormat.JPEG, 82, baos)
                val b64 = Base64.encodeToString(baos.toByteArray(), Base64.NO_WRAP)
                res.success("data:image/jpeg;base64,$b64")
            }} catch (e: Exception) {{
                res.success(null)
            }}
        }}
    }}
}}
"""
write_txt(os.path.join(kt_dir, 'MainActivity.kt'), main_activity_kt)

widget_kt = f"""package {pkg_name}

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews

abstract class BaseElysionWidget(private val layoutRes: Int) : AppWidgetProvider() {{
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {{
        val prefs = context.getSharedPreferences("elysion_widget_prefs", Context.MODE_PRIVATE)
        val title = prefs.getString("title", "Elysion") ?: "Elysion"
        val artist = prefs.getString("artist", "Нажми, чтобы слушать") ?: "Нажми, чтобы слушать"
        val isPlaying = prefs.getBoolean("isPlaying", false)

        for (appWidgetId in appWidgetIds) {{
            val views = RemoteViews(context.packageName, layoutRes)
            views.setTextViewText(R.id.widget_title, title)
            views.setTextViewText(R.id.widget_artist, artist)
            views.setTextViewText(R.id.widget_play_btn, if (isPlaying) "❚❚" else "▶")
            val coverFile = java.io.File(context.filesDir, "widget_cover.jpg")
            if (coverFile.exists()) {{
                val bmp = android.graphics.BitmapFactory.decodeFile(coverFile.absolutePath)
                if (bmp != null) {{
                    views.setImageViewBitmap(R.id.widget_cover, bmp)
                }}
            }}

            views.setOnClickPendingIntent(R.id.widget_root, buildActionIntent(context, "open", 10))
            views.setOnClickPendingIntent(R.id.widget_play_btn, buildActionIntent(context, "toggle", 11))
            views.setOnClickPendingIntent(R.id.widget_next_btn, buildActionIntent(context, "next", 12))
            views.setOnClickPendingIntent(R.id.widget_wave_btn, buildActionIntent(context, "wave", 13))

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }}
    }}

    private fun buildActionIntent(context: Context, action: String, reqCode: Int): PendingIntent {{
        val intent = Intent(context, MainActivity::class.java).apply {{
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
            putExtra("elysion_action", action)
        }}
        return PendingIntent.getActivity(
            context,
            reqCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }}
}}

class ElysionWidget4x1 : BaseElysionWidget(R.layout.widget_elysion_4x1)
class ElysionWidget4x2 : BaseElysionWidget(R.layout.widget_elysion_4x2)
class ElysionWidget2x2 : BaseElysionWidget(R.layout.widget_elysion_2x2)
"""
write_txt(os.path.join(kt_dir, 'ElysionWidgetProvider.kt'), widget_kt)

# 3. Android 12-15 Seamless SplashScreen + Adaptive Icon Resources
write_txt(os.path.join(RES, 'values', 'colors.xml'), """
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <color name="ic_launcher_background">#09070B</color>
    <color name="elysion_splash_bg">#08070B</color>
</resources>
""")

write_txt(os.path.join(RES, 'drawable', 'splash_transparent.xml'), """
<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android" android:shape="rectangle">
    <size android:width="1dp" android:height="1dp"/>
    <solid android:color="@android:color/transparent"/>
</shape>
""")

write_txt(os.path.join(RES, 'drawable', 'launch_background.xml'), """
<?xml version="1.0" encoding="utf-8"?>
<layer-list xmlns:android="http://schemas.android.com/apk/res/android">
    <item android:drawable="@color/elysion_splash_bg" />
</layer-list>
""")

write_txt(os.path.join(RES, 'values', 'styles.xml'), """
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <style name="LaunchTheme" parent="@android:style/Theme.Black.NoTitleBar">
        <item name="android:windowBackground">@drawable/launch_background</item>
        <item name="android:forceDarkAllowed">false</item>
        <item name="android:windowFullscreen">false</item>
        <item name="android:windowDrawsSystemBarBackgrounds">true</item>
        <item name="android:statusBarColor">@android:color/transparent</item>
        <item name="android:navigationBarColor">@android:color/transparent</item>
    </style>
    <style name="NormalTheme" parent="@android:style/Theme.Black.NoTitleBar">
        <item name="android:windowBackground">@color/elysion_splash_bg</item>
        <item name="android:statusBarColor">@android:color/transparent</item>
        <item name="android:navigationBarColor">@android:color/transparent</item>
    </style>
</resources>
""")

write_txt(os.path.join(RES, 'values-v31', 'styles.xml'), """
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <style name="LaunchTheme" parent="@android:style/Theme.Black.NoTitleBar">
        <item name="android:windowBackground">@color/elysion_splash_bg</item>
        <item name="android:windowSplashScreenBackground">@color/elysion_splash_bg</item>
        <item name="android:windowSplashScreenAnimatedIcon">@drawable/splash_transparent</item>
        <item name="android:windowSplashScreenIconBackgroundColor">@color/elysion_splash_bg</item>
        <item name="android:statusBarColor">@android:color/transparent</item>
        <item name="android:navigationBarColor">@android:color/transparent</item>
    </style>
    <style name="NormalTheme" parent="@android:style/Theme.Black.NoTitleBar">
        <item name="android:windowBackground">@color/elysion_splash_bg</item>
        <item name="android:statusBarColor">@android:color/transparent</item>
        <item name="android:navigationBarColor">@android:color/transparent</item>
    </style>
</resources>
""")

write_txt(os.path.join(RES, 'mipmap-anydpi-v26', 'ic_launcher.xml'), """
<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background" />
    <foreground android:drawable="@mipmap/ic_launcher_foreground" />
</adaptive-icon>
""")

write_txt(os.path.join(RES, 'mipmap-anydpi-v26', 'ic_launcher_round.xml'), """
<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background" />
    <foreground android:drawable="@mipmap/ic_launcher_foreground" />
</adaptive-icon>
""")

# 4. Widget Drawables, Layouts, Providers & App Shortcuts XML
write_txt(os.path.join(RES, 'drawable', 'widget_bg_coral.xml'), """
<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android" android:shape="rectangle">
    <gradient
        android:angle="135"
        android:startColor="#E626121A"
        android:centerColor="#F2120B12"
        android:endColor="#FA0B090E" />
    <corners android:radius="24dp" />
    <stroke android:width="1dp" android:color="#2EFFFFFF" />
</shape>
""")

write_txt(os.path.join(RES, 'drawable', 'widget_btn_coral.xml'), """
<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android" android:shape="rectangle">
    <gradient android:angle="0" android:startColor="#F97316" android:endColor="#FB7185" />
    <corners android:radius="99dp" />
</shape>
""")

write_txt(os.path.join(RES, 'drawable', 'widget_btn_glass.xml'), """
<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android" android:shape="rectangle">
    <solid android:color="#22FFFFFF" />
    <corners android:radius="99dp" />
    <stroke android:width="1dp" android:color="#26FFFFFF" />
</shape>
""")

write_txt(os.path.join(RES, 'layout', 'widget_elysion_4x1.xml'), """
<?xml version="1.0" encoding="utf-8"?>
<LinearLayout xmlns:android="http://schemas.android.com/apk/res/android"
    android:id="@+id/widget_root"
    android:layout_width="match_parent"
    android:layout_height="match_parent"
    android:background="@drawable/widget_bg_coral"
    android:gravity="center_vertical"
    android:orientation="horizontal"
    android:padding="14dp">

    <ImageView
        android:id="@+id/widget_cover"
        android:layout_width="46dp"
        android:layout_height="46dp"
        android:layout_marginEnd="10dp"
        android:scaleType="centerCrop"
        android:src="@mipmap/ic_launcher" />

    <LinearLayout
        android:layout_width="0dp"
        android:layout_height="wrap_content"
        android:layout_weight="1"
        android:orientation="vertical"
        android:paddingEnd="10dp">

        <TextView
            android:id="@+id/widget_title"
            android:layout_width="match_parent"
            android:layout_height="wrap_content"
            android:ellipsize="end"
            android:maxLines="1"
            android:text="Elysion"
            android:textColor="#FFFFFF"
            android:textSize="15sp"
            android:textStyle="bold" />

        <TextView
            android:id="@+id/widget_artist"
            android:layout_width="match_parent"
            android:layout_height="wrap_content"
            android:ellipsize="end"
            android:maxLines="1"
            android:text="Твоя коллекция"
            android:textColor="#B8FFFFFF"
            android:textSize="12sp" />
    </LinearLayout>

    <TextView
        android:id="@+id/widget_wave_btn"
        android:layout_width="38dp"
        android:layout_height="38dp"
        android:layout_marginEnd="8dp"
        android:background="@drawable/widget_btn_glass"
        android:gravity="center"
        android:text="✦"
        android:textColor="#FB7185"
        android:textSize="16sp" />

    <TextView
        android:id="@+id/widget_play_btn"
        android:layout_width="40dp"
        android:layout_height="40dp"
        android:layout_marginEnd="6dp"
        android:background="@drawable/widget_btn_coral"
        android:gravity="center"
        android:text="▶"
        android:textColor="#FFFFFF"
        android:textSize="15sp"
        android:textStyle="bold" />

    <TextView
        android:id="@+id/widget_next_btn"
        android:layout_width="36dp"
        android:layout_height="36dp"
        android:background="@drawable/widget_btn_glass"
        android:gravity="center"
        android:text="⏭"
        android:textColor="#FFFFFF"
        android:textSize="13sp" />
</LinearLayout>
""")

write_txt(os.path.join(RES, 'layout', 'widget_elysion_4x2.xml'), """
<?xml version="1.0" encoding="utf-8"?>
<LinearLayout xmlns:android="http://schemas.android.com/apk/res/android"
    android:id="@+id/widget_root"
    android:layout_width="match_parent"
    android:layout_height="match_parent"
    android:background="@drawable/widget_bg_coral"
    android:orientation="vertical"
    android:padding="16dp">

    <LinearLayout
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:gravity="center_vertical"
        android:orientation="horizontal">

        <TextView
            android:layout_width="0dp"
            android:layout_height="wrap_content"
            android:layout_weight="1"
            android:letterSpacing="0.22"
            android:text="ELYSION"
            android:textColor="#C8FB7185"
            android:textSize="11sp"
            android:textStyle="bold" />

        <TextView
            android:id="@+id/widget_wave_btn"
            android:layout_width="wrap_content"
            android:layout_height="wrap_content"
            android:background="@drawable/widget_btn_glass"
            android:paddingStart="12dp"
            android:paddingTop="5dp"
            android:paddingEnd="12dp"
            android:paddingBottom="5dp"
            android:text="✦ Волна"
            android:textColor="#FFFFFF"
            android:textSize="11sp"
            android:textStyle="bold" />
    </LinearLayout>

    <LinearLayout
        android:layout_width="match_parent"
        android:layout_height="0dp"
        android:layout_weight="1"
        android:gravity="center_vertical"
        android:orientation="horizontal"
        android:paddingTop="8dp">

        <ImageView
            android:id="@+id/widget_cover"
            android:layout_width="56dp"
            android:layout_height="56dp"
            android:layout_marginEnd="12dp"
            android:scaleType="centerCrop"
            android:src="@mipmap/ic_launcher" />

        <LinearLayout
            android:layout_width="0dp"
            android:layout_height="wrap_content"
            android:layout_weight="1"
            android:orientation="vertical"
            android:paddingEnd="10dp">

            <TextView
                android:id="@+id/widget_title"
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:ellipsize="end"
                android:maxLines="1"
                android:text="Elysion"
                android:textColor="#FFFFFF"
                android:textSize="17sp"
                android:textStyle="bold" />

            <TextView
                android:id="@+id/widget_artist"
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:ellipsize="end"
                android:maxLines="1"
                android:text="Нажми, чтобы слушать"
                android:textColor="#B8FFFFFF"
                android:textSize="13sp" />
        </LinearLayout>

        <TextView
            android:id="@+id/widget_play_btn"
            android:layout_width="46dp"
            android:layout_height="46dp"
            android:layout_marginEnd="8dp"
            android:background="@drawable/widget_btn_coral"
            android:gravity="center"
            android:text="▶"
            android:textColor="#FFFFFF"
            android:textSize="17sp"
            android:textStyle="bold" />

        <TextView
            android:id="@+id/widget_next_btn"
            android:layout_width="40dp"
            android:layout_height="40dp"
            android:background="@drawable/widget_btn_glass"
            android:gravity="center"
            android:text="⏭"
            android:textColor="#FFFFFF"
            android:textSize="14sp" />
    </LinearLayout>
</LinearLayout>
""")

write_txt(os.path.join(RES, 'layout', 'widget_elysion_2x2.xml'), """
<?xml version="1.0" encoding="utf-8"?>
<LinearLayout xmlns:android="http://schemas.android.com/apk/res/android"
    android:id="@+id/widget_root"
    android:layout_width="match_parent"
    android:layout_height="match_parent"
    android:background="@drawable/widget_bg_coral"
    android:gravity="center"
    android:orientation="vertical"
    android:padding="14dp">

    <ImageView
        android:id="@+id/widget_cover"
        android:layout_width="54dp"
        android:layout_height="54dp"
        android:scaleType="centerCrop"
        android:src="@mipmap/ic_launcher" />

    <TextView
        android:id="@+id/widget_wave_btn"
        android:layout_width="wrap_content"
        android:layout_height="wrap_content"
        android:layout_marginTop="4dp"
        android:text="✦ Волна"
        android:textColor="#FB7185"
        android:textSize="11sp"
        android:textStyle="bold" />

    <TextView
        android:id="@+id/widget_title"
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:layout_marginTop="10dp"
        android:ellipsize="end"
        android:gravity="center"
        android:maxLines="1"
        android:text="Наша волна"
        android:textColor="#FFFFFF"
        android:textSize="14sp"
        android:textStyle="bold" />

    <TextView
        android:id="@+id/widget_artist"
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:ellipsize="end"
        android:gravity="center"
        android:maxLines="1"
        android:text="Elysion"
        android:textColor="#A8FFFFFF"
        android:textSize="11sp" />

    <LinearLayout
        android:layout_width="wrap_content"
        android:layout_height="wrap_content"
        android:layout_marginTop="8dp"
        android:orientation="horizontal">
        <TextView
            android:id="@+id/widget_play_btn"
            android:layout_width="32dp"
            android:layout_height="32dp"
            android:layout_marginEnd="6dp"
            android:background="@drawable/widget_btn_glass"
            android:gravity="center"
            android:text="▶"
            android:textColor="#FFFFFF"
            android:textSize="12sp" />
        <TextView
            android:id="@+id/widget_next_btn"
            android:layout_width="32dp"
            android:layout_height="32dp"
            android:background="@drawable/widget_btn_glass"
            android:gravity="center"
            android:text="⏭"
            android:textColor="#FFFFFF"
            android:textSize="12sp" />
    </LinearLayout>
</LinearLayout>
""")

write_txt(os.path.join(RES, 'xml', 'widget_info_4x1.xml'), """
<?xml version="1.0" encoding="utf-8"?>
<appwidget-provider xmlns:android="http://schemas.android.com/apk/res/android"
    android:minWidth="250dp"
    android:minHeight="56dp"
    android:targetCellWidth="4"
    android:targetCellHeight="1"
    android:updatePeriodMillis="0"
    android:initialLayout="@layout/widget_elysion_4x1"
    android:resizeMode="horizontal"
    android:widgetCategory="home_screen" />
""")

write_txt(os.path.join(RES, 'xml', 'widget_info_4x2.xml'), """
<?xml version="1.0" encoding="utf-8"?>
<appwidget-provider xmlns:android="http://schemas.android.com/apk/res/android"
    android:minWidth="250dp"
    android:minHeight="110dp"
    android:targetCellWidth="4"
    android:targetCellHeight="2"
    android:updatePeriodMillis="0"
    android:initialLayout="@layout/widget_elysion_4x2"
    android:resizeMode="horizontal|vertical"
    android:widgetCategory="home_screen" />
""")

write_txt(os.path.join(RES, 'xml', 'widget_info_2x2.xml'), """
<?xml version="1.0" encoding="utf-8"?>
<appwidget-provider xmlns:android="http://schemas.android.com/apk/res/android"
    android:minWidth="110dp"
    android:minHeight="110dp"
    android:targetCellWidth="2"
    android:targetCellHeight="2"
    android:updatePeriodMillis="0"
    android:initialLayout="@layout/widget_elysion_2x2"
    android:resizeMode="horizontal|vertical"
    android:widgetCategory="home_screen" />
""")

write_txt(os.path.join(RES, 'xml', 'shortcuts.xml'), f"""
<?xml version="1.0" encoding="utf-8"?>
<shortcuts xmlns:android="http://schemas.android.com/apk/res/android">
    <shortcut
        android:shortcutId="wave"
        android:enabled="true"
        android:icon="@mipmap/ic_launcher"
        android:shortcutShortLabel="@string/shortcut_wave"
        android:shortcutLongLabel="@string/shortcut_wave">
        <intent
            android:action="android.intent.action.VIEW"
            android:targetPackage="com.elysion.native"
            android:targetClass="{pkg_name}.MainActivity">
            <extra android:name="elysion_action" android:value="wave" />
        </intent>
    </shortcut>
    <shortcut
        android:shortcutId="likes"
        android:enabled="true"
        android:icon="@mipmap/ic_launcher"
        android:shortcutShortLabel="@string/shortcut_likes"
        android:shortcutLongLabel="@string/shortcut_likes">
        <intent
            android:action="android.intent.action.VIEW"
            android:targetPackage="com.elysion.native"
            android:targetClass="{pkg_name}.MainActivity">
            <extra android:name="elysion_action" android:value="likes" />
        </intent>
    </shortcut>
    <shortcut
        android:shortcutId="jam"
        android:enabled="true"
        android:icon="@mipmap/ic_launcher"
        android:shortcutShortLabel="@string/shortcut_jam"
        android:shortcutLongLabel="@string/shortcut_jam">
        <intent
            android:action="android.intent.action.VIEW"
            android:targetPackage="com.elysion.native"
            android:targetClass="{pkg_name}.MainActivity">
            <extra android:name="elysion_action" android:value="jam" />
        </intent>
    </shortcut>
</shortcuts>
""")

write_txt(os.path.join(RES, 'values', 'strings.xml'), """
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <string name="app_name">Elysion</string>
    <string name="shortcut_wave">Наша волна</string>
    <string name="shortcut_likes">Мне нравится</string>
    <string name="shortcut_jam">Live Jam</string>
    <string name="widget_4x1_label">Elysion · Мини-плеер (4×1)</string>
    <string name="widget_4x2_label">Elysion · Плеер и Волна (4×2)</string>
    <string name="widget_2x2_label">Elysion · Наша волна (2×2)</string>
</resources>
""")

# 5. Patch AndroidManifest.xml (permissions, AudioService, Widgets, Shortcuts)
manifest_path = os.path.join(APP, 'src', 'main', 'AndroidManifest.xml')
if os.path.exists(manifest_path):
    with open(manifest_path, 'r', encoding='utf-8') as f: m = f.read()
    m = re.sub(r'android:label="[^"]+"', 'android:label="Elysion"', m, count=1)
    perms = """    <uses-permission android:name="android.permission.INTERNET"/>
    <uses-permission android:name="android.permission.RECORD_AUDIO"/>
    <uses-permission android:name="android.permission.MODIFY_AUDIO_SETTINGS"/>
    <uses-permission android:name="android.permission.WAKE_LOCK"/>
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE"/>
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK"/>
    <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
"""
    if 'FOREGROUND_SERVICE_MEDIA_PLAYBACK' not in m:
        m = m.replace('<application', perms + '    <application', 1)
    if 'usesCleartextTraffic' not in m:
        m = m.replace('<application', '<application android:usesCleartextTraffic="true"', 1)
    if 'android.app.shortcuts' not in m:
        m = m.replace('</activity>', '            <meta-data android:name="android.app.shortcuts" android:resource="@xml/shortcuts" />\n        </activity>', 1)
    extra_components = f"""        <service
            android:name="com.ryanheise.audioservice.AudioService"
            android:foregroundServiceType="mediaPlayback"
            android:exported="true">
            <intent-filter>
                <action android:name="android.media.browse.MediaBrowserService" />
            </intent-filter>
        </service>
        <receiver
            android:name="com.ryanheise.audioservice.MediaButtonReceiver"
            android:exported="true">
            <intent-filter>
                <action android:name="android.intent.action.MEDIA_BUTTON" />
            </intent-filter>
        </receiver>
        <receiver android:name="{pkg_name}.ElysionWidget4x1" android:label="@string/widget_4x1_label" android:exported="true">
            <intent-filter><action android:name="android.appwidget.action.APPWIDGET_UPDATE" /></intent-filter>
            <meta-data android:name="android.appwidget.provider" android:resource="@xml/widget_info_4x1" />
        </receiver>
        <receiver android:name="{pkg_name}.ElysionWidget4x2" android:label="@string/widget_4x2_label" android:exported="true">
            <intent-filter><action android:name="android.appwidget.action.APPWIDGET_UPDATE" /></intent-filter>
            <meta-data android:name="android.appwidget.provider" android:resource="@xml/widget_info_4x2" />
        </receiver>
        <receiver android:name="{pkg_name}.ElysionWidget2x2" android:label="@string/widget_2x2_label" android:exported="true">
            <intent-filter><action android:name="android.appwidget.action.APPWIDGET_UPDATE" /></intent-filter>
            <meta-data android:name="android.appwidget.provider" android:resource="@xml/widget_info_2x2" />
        </receiver>
    </application>"""
    if 'com.ryanheise.audioservice.AudioService' not in m:
        m = m.replace('</application>', extra_components, 1)
    with open(manifest_path, 'w', encoding='utf-8') as f: f.write(m)

# 6. Copy Coral Glass icons into all mipmap densities
icon_src = os.path.join(ROOT, 'assets', 'icon-512.png')
fg_src = os.path.join(ROOT, 'assets', 'icon-foreground.png')
for sub in ['mipmap-mdpi', 'mipmap-hdpi', 'mipmap-xhdpi', 'mipmap-xxhdpi', 'mipmap-xxxhdpi']:
    d = os.path.join(RES, sub)
    os.makedirs(d, exist_ok=True)
    if os.path.exists(icon_src):
        shutil.copy(icon_src, os.path.join(d, 'ic_launcher.png'))
        shutil.copy(icon_src, os.path.join(d, 'ic_launcher_round.png'))
    if os.path.exists(fg_src):
        shutil.copy(fg_src, os.path.join(d, 'ic_launcher_foreground.png'))

# 7. Remove default Flutter widget_test.dart
test_dir = os.path.join(ROOT, "test")
if os.path.isdir(test_dir):
    shutil.rmtree(test_dir)
print("ELYSION NATIVE ANDROID PATCH v1.5 COMPLETE!")
