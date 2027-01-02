from PIL import Image, ImageDraw
import json, os
S=4; W=512*S
def lerp(a,b,t): return tuple(int(a[i]+(b[i]-a[i])*t) for i in range(3))
def grad(w,h,c1,c2,vertical=False):
    img=Image.new('RGB',(w,h))
    px=img.load()
    for y in range(h):
        for x in range(0,w,4):
            t=(y/h) if vertical else (x+y)/(w+h)
            c=lerp(c1,c2,t)
            for dx in range(4):
                if x+dx<w: px[x+dx,y]=c
    return img
def render(maskable=False):
    # background
    bg=grad(W,W,(13,148,136),(79,70,229)).convert('RGBA')
    if not maskable:
        mask=Image.new('L',(W,W),0); ImageDraw.Draw(mask).rounded_rectangle([0,0,W-1,W-1],116*S,fill=255)
        bg.putalpha(mask)
    d=ImageDraw.Draw(bg)
    # scale/offset for maskable safe zone
    k=0.78 if maskable else 1.0; off=(512-512*k)/2
    def X(v): return (off+v*k)*S
    def R(x,y,w,h): return [X(x),X(y),X(x+w),X(y+h)]
    def rr(x,y,w,h,r,fill): d.rounded_rectangle(R(x,y,w,h),r*k*S,fill=fill)
    def line(pts,w,fill):
        p=[(X(x),X(y)) for x,y in pts]; d.line(p,fill=fill,width=int(w*k*S),joint='curve')
        for x,y in p: d.ellipse([x-w*k*S/2,y-w*k*S/2,x+w*k*S/2,y+w*k*S/2],fill=fill)
    def circ(cx,cy,r,fill): d.ellipse(R(cx-r,cy-r,2*r,2*r),fill=fill)
    def quad(p0,p1,p2,w,fill):
        pts=[]
        for i in range(41):
            t=i/40; x=(1-t)**2*p0[0]+2*(1-t)*t*p1[0]+t*t*p2[0]; y=(1-t)**2*p0[1]+2*(1-t)*t*p1[1]+t*t*p2[1]; pts.append((x,y))
        line(pts,w,fill)
    line([(256,58),(256,104)],18,(248,250,252,255))
    circ(256,48,24,(250,204,21,255))
    rr(62,224,44,104,22,(49,46,129,255)); rr(406,224,44,104,22,(49,46,129,255))
    rr(96,104,320,300,92,(248,250,252,255))
    # face gradient clipped
    face=grad(int(248*k*S),int(228*k*S),(30,41,59),(11,18,38),vertical=True).convert('RGBA')
    fm=Image.new('L',face.size,0); ImageDraw.Draw(fm).rounded_rectangle([0,0,face.width-1,face.height-1],64*k*S,fill=255); face.putalpha(fm)
    bg.alpha_composite(face,(int(X(132)),int(X(140)))); d=ImageDraw.Draw(bg)
    circ(202,238,26,(45,212,191,255)); circ(211,229,8,(240,253,250,255))
    quad((288,238),(316,218),(344,238),17,(45,212,191,255))
    quad((202,312),(262,344),(322,300),16,(165,180,252,255))
    rr(226,424,60,14,7,(248,250,252,217))
    return bg
import pathlib; root=str(pathlib.Path(__file__).resolve().parent.parent)
master=render(); mask=render(maskable=True)
def save(img,path,size,flatten=False):
    im=img.resize((size,size),Image.LANCZOS)
    if flatten:
        base=Image.new('RGB',(size,size),(13,148,136)); base.paste(im,mask=im.split()[3]); im=base
    os.makedirs(os.path.dirname(path),exist_ok=True); im.save(path,optimize=True)
for name,size in [('mdpi',48),('hdpi',72),('xhdpi',96),('xxhdpi',144),('xxxhdpi',192)]:
    save(master,f'{root}/android/app/src/main/res/mipmap-{name}/ic_launcher.png',size)
for base in ['web','docs/app']:
    save(master,f'{root}/{base}/icons/Icon-192.png',192); save(master,f'{root}/{base}/icons/Icon-512.png',512)
    save(mask,f'{root}/{base}/icons/Icon-maskable-192.png',192); save(mask,f'{root}/{base}/icons/Icon-maskable-512.png',512)
    save(master,f'{root}/{base}/icons/apple-touch-icon.png',180,flatten=True); save(master,f'{root}/{base}/favicon.png',32)
save(master,f'{root}/fastlane/metadata/android/en-US/images/icon.png',512)

# iOS
contents=json.load(open(f'{root}/ios/Runner/Assets.xcassets/AppIcon.appiconset/Contents.json'))
for im in contents['images']:
    size=int(float(im['size'].split('x')[0])*int(im['scale'][0]))
    save(master,f"{root}/ios/Runner/Assets.xcassets/AppIcon.appiconset/{im['filename']}",size,flatten=True)
# Windows ICO
master.resize((256,256),Image.LANCZOS).save(f'{root}/windows/runner/resources/app_icon.ico',sizes=[(16,16),(32,32),(48,48),(64,64),(128,128),(256,256)])
print('done')
