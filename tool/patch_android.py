import re, pathlib
m = pathlib.Path('android/app/src/main/AndroidManifest.xml')
s = m.read_text()
s = s.replace('<application', '<uses-permission android:name="android.permission.INTERNET"/>\n    <application android:usesCleartextTraffic="true"', 1)
s = s.replace('android:launchMode="singleTop"', 'android:launchMode="singleTask"')
s = s.replace('</activity>', '''    <intent-filter>
                <action android:name="android.intent.action.SEND"/>
                <category android:name="android.intent.category.DEFAULT"/>
                <data android:mimeType="text/*"/>
            </intent-filter>
        </activity>''', 1)
s = s.replace('android:label="video_vault"', 'android:label="Video Vault"')
m.write_text(s)
g = pathlib.Path('android/app/build.gradle')
g.write_text(re.sub(r'compileSdk\s*=?\s*flutter\.compileSdkVersion', 'compileSdk = 35', g.read_text()))
with open('android/gradle.properties', 'a') as f:
    f.write('\nkotlin.jvm.target.validation.mode=warning\n')
