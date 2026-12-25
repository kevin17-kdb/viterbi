"""Generate a deterministic paired experiment. Python 3.10+, standard library."""
import random
import math

def encode(bits):
    r=0
    for b in bits+[0]*6:
        r=((r<<1)|b)&127
        yield tuple((r&p).bit_count()%2 for p in (0o171,0o133))

def decode(pairs, peak):
    # Forward expansion, carrying whole candidate messages. No traceback RAM.
    paths={0:(0,0)}
    for x,y in pairs:
        nxt={}
        for prev in sorted(paths):
            d,msg=paths[prev]
            for bit in (0,1):
                r=2*prev+bit
                a=(r&0o171).bit_count()%2
                b=(r&0o133).bit_count()%2
                score=d+abs(x-a*peak)+abs(y-b*peak)
                dest=r%64
                if dest not in nxt or score<nxt[dest][0]:
                    nxt[dest]=(score,2*msg+bit)
        paths=nxt
    return paths[0][1]>>6

def generate():
    rng=random.Random(640171)
    with open('sim/vectors.hex','w') as f:
        for sigma in (0,0.7,0.9,1.1):
            err=[0,0]
            for n in range(64):
                bits=[rng.randrange(2) for _ in range(122)]
                if n<3 and not sigma:
                    bits=[[0]*122,[1]*122,[0,1]*61][n]
                def sample(b):
                    v=2*b-1+rng.gauss(0,sigma)
                    return max(0,min(7,math.floor(4+2*v)))
                soft=[(sample(a),sample(b)) for a,b in encode(bits)]
                hard=[(a>>2,b>>2) for a,b in soft]
                data=int(''.join(map(str,bits)),2)
                h,s=decode(hard,1),decode(soft,7)
                err[0]+=(data^h).bit_count()
                err[1]+=(data^s).bit_count()
                packed=sum((8*a+b)<<(6*i) for i,(a,b) in enumerate(soft))
                print(f'{(packed<<366 | data<<244 | h<<122 | s):0284x}',file=f)
            print(f'sigma={sigma}  bits=7808  hard_errors={err[0]}  soft_errors={err[1]}')
            if sigma==0:
                assert err==[0,0]
if __name__=='__main__':
    generate()
