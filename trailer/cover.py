"""Render the matching 16:9 cover from the HK-09 graphic sequence."""
import picture as p
from picture import *
m=np.zeros((H,W),np.uint8)
m[251:371,56:656]=cv.resize(logo,(600,120),interpolation=cv.INTER_AREA)
y,x=np.mgrid[:H,:W]
m[np.abs(y-311+(x-356)*.085)<1.3]=0
m[398:482,54:641]=255
typeface=lettering('GAMEPLAY TRAILER',147,nimbus,14)
m[414:464,73:620]=255-cv.resize(typeface,(547,50),interpolation=cv.INTER_AREA)
for k in range(6): cv.rectangle(m,(59+16*k,204),(68+16*k,229),255,-1)
cv.line(m,(167,228),(510,228),255,3,cv.LINE_AA)
m[202:230,534:655]=cv.resize(lettering('HK-09',72,mono,9),(121,28),interpolation=cv.INTER_AREA)
m=cv.warpAffine(m,np.float32([[1,-.044,17],[0,1,0]]),S)
p.type_hk=m
img=next(render(byname['warning'],[byname['warning'].start+20]))[1]
cv.imwrite(str(BUILD / 'GRAFT-Cover.jpg'),img,[cv.IMWRITE_JPEG_QUALITY,98])
