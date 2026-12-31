from sheet import *
from PIL import ImageFont, ImageEnhance, ImageOps
import numpy as np
def grade(im,k=1.06,s=1.2):
    a=np.asarray(im.convert('RGB')).astype('f'); l=a.mean(-1,keepdims=True); a=(l+(a-l)*s)*k; a=np.where(a>205,205+50*(1-np.exp(-(a-205)/50)),a); return Image.fromarray(np.clip(a,0,255).astype('u1'))
def tint(im): 
    g=np.asarray(ImageOps.autocontrast(im.convert('L'),cutoff=1)).astype('f')/255; return Image.fromarray((g[...,None]*np.array([150,200,255])).clip(0,255).astype('u1'))
F=lambda n:ImageFont.truetype('/tmp/f.ttf',n)
