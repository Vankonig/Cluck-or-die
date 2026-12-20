#!/usr/bin/env python3
"""Previews MOCK Alpha 5.2 (assets y fuentes reales del proyecto).
No son capturas del simulador: reproducen la geometría nueva centrada/
contenida para revisar alineamiento antes del build."""
from PIL import Image, ImageDraw, ImageFont
import pathlib
ROOT = pathlib.Path(__file__).resolve().parent.parent
ASSETS = ROOT / "CluckOrDie/Assets.xcassets"
OUT = ROOT / "previews"; OUT.mkdir(exist_ok=True)
NAVY=(10,16,34); PANEL=(24,32,58); GOLD=(232,184,64); CREAM=(245,238,214)
DIM=(176,184,204); CYAN=(96,214,232); GREEN=(86,196,96); WOOD=(122,76,36)
RED=(224,64,52)
def asset(name):
    files=sorted((ASSETS/f"{name}.imageset").glob("*.png"))
    return Image.open(files[0]).convert("RGBA") if files else Image.new("RGBA",(64,64))
def font(size,pixel=False):
    name="PressStart2P-Regular.ttf" if pixel else "VT323-Regular.ttf"
    return ImageFont.truetype(str(ROOT/"CluckOrDie/Fonts"/name),size)
def paste(img,name,box):
    a=asset(name); a.thumbnail((box[2]-box[0],box[3]-box[1]),Image.NEAREST)
    img.alpha_composite(a,(box[0]+(box[2]-box[0]-a.width)//2,
                           box[1]+(box[3]-box[1]-a.height)//2))
def center(d,cx,cy,text,f,fill=CREAM,maxw=None):
    size=f.size; pixel="PressStart" in str(f.path)
    while maxw and d.textbbox((0,0),text,font=f)[2]>maxw and size>9:
        size-=1; f=font(size,pixel)
    b=d.textbbox((0,0),text,font=f); d.text((cx-(b[2]-b[0])/2-b[0],cy-(b[3]-b[1])/2-b[1]),text,font=f,fill=fill)
def panel(d,box,fill=PANEL,outline=GOLD,r=18,w=3):
    d.rounded_rectangle(box,radius=r,fill=fill,outline=outline,width=w)
def mock(d,W):
    d.rounded_rectangle((W-92,8,W-8,34),radius=8,fill=(0,0,0),outline=GOLD,width=2)
    center(d,W-50,21,"MOCK",font(20),GOLD)
def card(img,d,x,y,w,h,tag,name,detail,icon,recipe):
    panel(d,(x,y,x+w,y+h))
    d.ellipse((x+14,y+18,x+74,y+78),fill=NAVY,outline=GOLD,width=3)
    paste(img,icon,(x+19,y+23,x+69,y+73))
    tcx=x+86+(w-100)//2
    center(d,tcx,y+20,tag,font(21),CYAN,maxw=w-110)
    center(d,tcx,y+46,name,font(16,True),CREAM,maxw=w-110)
    center(d,tcx,y+76,detail,font(23),DIM,maxw=w-110)
    if recipe:
        ry=y+h-44; rw=min(218*2,w-24-104-8) if w>500 else min(218,w-136)
        # escala 2x en lienzo grande: receta + botón centrados como grupo
        bw=104 if w<500 else 150; rw=w-24-bw-8
        gx=x+(w-(rw+8+bw))//2
        panel(d,(gx,ry,gx+rw,ry+36),fill=NAVY,outline=GOLD,r=18,w=2)
        paste(img,recipe[0],(gx+6,ry+5,gx+32,ry+31))
        center(d,gx+40,ry+18,"+",font(24),GOLD)
        paste(img,recipe[1],(gx+48,ry+5,gx+74,ry+31))
        center(d,gx+82,ry+18,">",font(24),GOLD)
        paste(img,recipe[2],(gx+90,ry+4,gx+118,ry+32))
        words=recipe[3].split(); lines=[recipe[3]]
        if len(recipe[3])>16:
            mid=len(words)//2; lines=[" ".join(words[:mid])," ".join(words[mid:])]
        for li,line in enumerate(lines):
            center(d,gx+118+(rw-124)//2,ry+18+(li-(len(lines)-1)/2)*17,line,font(21),GOLD,maxw=rw-128)
        panel(d,(gx+rw+8,ry,gx+rw+8+bw,ry+36),fill=WOOD,outline=GOLD,r=12,w=2)
        center(d,gx+rw+8+bw//2,ry+18,"📖 Ver receta" if bw>120 else "Ver receta",font(23),GOLD)
def cards_screen(W,H,path):
    img=Image.new("RGBA",(W,H),NAVY+(255,)); d=ImageDraw.Draw(img)
    paste(img,"corn",(W//2-26,54,W//2+26,106))
    center(d,W//2,132,"¡NIVEL 12!",font(30,True),GOLD)
    center(d,W//2,164,"Elige una mejora, campeón",font(26),CREAM)
    cw=W-32; ch=140 if H>800 else 123; y=196
    card(img,d,16,y,cw,ch,"ARMA · NIVEL 4 → 5","Escopeta de Maíz",
         "5 perdigones de 7 · de cerca: 122","gun_shotgun",
         ("gun_shotgun","shield","corn","CAÑÓN DE MAZORCA"))
    card(img,d,16,y+ch+10,cw,ch,"★ ARMA NUEVA","Herraduras",
         "3 herraduras que rebotan · daño 31","star",
         ("star","heart","star","HERRADURAS DEL DESTINO"))
    card(img,d,16,y+2*(ch+10),cw,ch,"PASIVA · NIVEL 1 → 2","Cáscara Dura",
         "Cada golpe duele 3.0 menos","shield",None)
    by=y+3*ch+28
    panel(d,(W//2-126,by,W//2+126,by+44),fill=(38,120,64),r=14)
    center(d,W//2,by+22,"OTRA MANO  x2",font(26),CREAM)
    mock(d,W); img.convert("RGB").save(OUT/path)
cards_screen(393,852,"alpha52-tarjeta-escopeta.png")
cards_screen(375,667,"alpha52-se-cartas.png")
# Menú
W,H=393,852; img=asset("menu_bg").resize((W,H)); img=Image.alpha_composite(img,Image.new("RGBA",(W,H),(4,8,20,70)))
d=ImageDraw.Draw(img); center(d,W//2,150,"CLUCK",font(52,True),CREAM)
center(d,W//2,205,"OR DIE",font(34,True),RED)
panel(d,(28,270,W-28,362),fill=WOOD,r=16,w=4); center(d,W//2,316,"▶ JUGAR",font(42,True),CREAM)
for i,(label,icon) in enumerate([("Personajes","portrait_chicken"),("Niveles","corn"),("Mejoras","star"),("Misiones","feather")]):
    x=14+i*94; panel(d,(x,392,x+86,510),fill=NAVY,r=14,w=2)
    paste(img,icon,(x+13,404,x+73,464)); center(d,x+43,488,label,font(21),CREAM,maxw=80)
panel(d,(53,560,W-53,606),fill=WOOD,r=14,w=2); center(d,W//2,583,"⚔ ARMAS · RECETAS",font(26),GOLD)
center(d,W//2,812,"Alpha 5.2 · 0.5.2 · Vankonig Studios",font(22),DIM); mock(d,W)
img.convert("RGB").save(OUT/"alpha52-menu.png")
# Pausa + recetario
for path,title,rows in [
 ("alpha52-pausa-receta.png","PAUSA",[("SEGUIR PELEANDO",GREEN),("Reiniciar la noche",PANEL),("Sonido: SÍ",PANEL),("Salir al menú",PANEL),("📖 Ver recetas",WOOD)]),
 ("alpha52-recetario.png","⚔ ARMAS",[("Escopeta + Cáscara → CAÑÓN DE MAZORCA",PANEL),("Herradura + Corazón → HERRADURAS DEL DESTINO",PANEL),("VOLVER A CARTAS",GREEN)])]:
    img=Image.new("RGBA",(W,H),NAVY+(255,)); d=ImageDraw.Draw(img)
    center(d,W//2,110,title,font(30,True),GOLD)
    y=180
    for text,fill in rows:
        panel(d,(36,y,W-36,y+64),fill=fill,r=16,w=3)
        center(d,W//2,y+32,text,font(25),CREAM,maxw=W-88); y+=84
    mock(d,W); img.convert("RGB").save(OUT/path)
# HUD ranged
img=Image.new("RGBA",(W,H),(18,42,30,255)); d=ImageDraw.Draw(img)
panel(d,(12,64,150,92),fill=NAVY,r=12,w=2); center(d,81,78,"110 / 110",font(24),CREAM)
panel(d,(156,58,237,98),fill=NAVY,r=14,w=2); center(d,196,78,"12:34",font(28),CREAM)
paste(img,"chicken1",(156,380,237,470))
for name,x,y,armed in [("fox1",250,300,True),("rat1",70,300,False),("rat1",90,520,False),("fox1",280,540,False)]:
    paste(img,name,(x,y,x+80,y+80))
    if armed:
        cx,cy=x+40,y-14; d.polygon([(cx,cy-11),(cx+11,cy),(cx,cy+11),(cx-11,cy)],fill=RED,outline=CREAM,width=2)
center(d,W//2,700,"Rombo rojo = tirador (minoría)",font(28),CREAM,maxw=W-24)
center(d,W//2,736,"Pausa al disparar/recargar: alcanzable",font(26),DIM,maxw=W-24)
mock(d,W); img.convert("RGB").save(OUT/"alpha52-hud-ranged.png")
print("previews mock:", sorted(p.name for p in OUT.glob("alpha52-*.png")))
