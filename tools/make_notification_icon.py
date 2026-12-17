"""Android notification small icon: the launcher emblem's winged sun in white.

Writes android-plugins/google-signin/src/main/res/drawable/sunstone_notification.xml
and puts the same file into the prebuilt AAR in addons/sunstone_google_signin/bin/
(an AAR keeps its resources as plain XML, so no Gradle rebuild is needed).
Run from the repo root: python3 tools/make_notification_icon.py
"""
import zipfile, shutil, os
import math
C=12.0; R=4.55; RW=1.35          # sun ring centre radius and stroke
T0,T1,TW=5.95,7.35,1.15          # ticks: inner, outer radius, width
N=12; OFF=15.0                   # 12 ticks, none horizontal (wings sit there)
WINGS=[(9.5,10.9,0.8),(11.3,12.7,1.8),(13.1,14.5,2.8)]  # y0,y1,x0 ; inner edge x=4.15
WX=7.6
P=[]  # (kind, data)
P.append(('ring',None))
for k in range(N):
    a=math.radians(OFF+360*k/N)
    if abs(math.sin(a))>0.5: P.append(('tick',a))  # side ticks are behind the wings
for y0,y1,x0 in WINGS: P.append(('wing',(y0,y1,x0)))
def petal_path(ang):  # ellipse petal from centre outward, like the old icon
    rx,ry=1.6,0.95; d=1.75
    cx=C+d*math.cos(math.radians(ang)); cy=C+d*math.sin(math.radians(ang))
    x1=C+(d-rx)*math.cos(math.radians(ang)); y1=C+(d-rx)*math.sin(math.radians(ang))
    dx=2*rx*math.cos(math.radians(ang)); dy=2*rx*math.sin(math.radians(ang))
    return f"M{x1:.2f},{y1:.2f}a{rx},{ry} {ang:.1f} 1,1 {dx:.2f},{dy:.2f}a{rx},{ry} {ang:.1f} 1,1 {-dx:.2f},{-dy:.2f}z", (cx,cy,rx,ry,ang)
xml=['<?xml version="1.0" encoding="utf-8"?>',
"<!-- The winged sun, white on clear: the small icon of Sunstone's notifications",
"     (the launcher emblem's sun, petals, ticks and stepped wings; tools/make_notification_icon.py). -->",
'<vector xmlns:android="http://schemas.android.com/apk/res/android"',
'    android:width="24dp" android:height="24dp"',
'    android:viewportWidth="24" android:viewportHeight="24">']
W='#FFFFFFFF'
xml.append(f'    <path android:strokeColor="{W}" android:strokeWidth="{RW}" android:fillColor="#00000000" android:pathData="M{C},{C-R}a{R},{R} 0 1,1 0,{2*R}a{R},{R} 0 1,1 0,{-2*R}z"/>')
for kind,a in P:
    if kind=='tick':
        x0,y0=C+T0*math.cos(a),C+T0*math.sin(a); x1,y1=C+T1*math.cos(a),C+T1*math.sin(a)
        xml.append(f'    <path android:strokeColor="{W}" android:strokeWidth="{TW}" android:strokeLineCap="round" android:pathData="M{x0:.2f},{y0:.2f}L{x1:.2f},{y1:.2f}"/>')
    if kind=='wing':
        y0,y1,x0=a
        for xa,xb in [(x0,WX),(24-WX,24-x0)]:
            xml.append(f'    <path android:fillColor="{W}" android:pathData="M{xa:.2f},{y0:.2f}H{xb:.2f}V{y1:.2f}H{xa:.2f}z"/>')
petals=[]
for ang in (45,135,225,315):
    d,geo=petal_path(ang); petals.append(geo)
    xml.append(f'    <path android:fillColor="{W}" android:pathData="{d}"/>')
xml.append('</vector>')
SRC='android-plugins/google-signin/src/main/res/drawable/sunstone_notification.xml'
AAR='addons/sunstone_google_signin/bin/sunstone-google-signin-release.aar'
data='\n'.join(xml)+'\n'
open(SRC,'w').write(data)
tmp=AAR+'.tmp'
with zipfile.ZipFile(AAR) as zi, zipfile.ZipFile(tmp,'w',zipfile.ZIP_DEFLATED) as zo:
    for it in zi.infolist():
        zo.writestr(it, data if it.filename=='res/drawable/sunstone_notification.xml' else zi.read(it.filename))
shutil.move(tmp,AAR)
print('wrote', SRC, 'and', AAR)
