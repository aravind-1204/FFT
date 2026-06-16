'''PYTHON FILE TO GENERATE FFT WEIGHTS'''


import numpy as np
import matplotlib.pyplot as plt

Fs = 100000
f = 12000
T = 1e-3

t = np.arange(0,T,1/Fs)
DFT_order = [0,4,2,6,1,5,3,7]
signal = np.zeros((len(t),2))

sin = np.sin(2*np.pi*f*t)
print(np.shape(sin), np.shape(signal))
# signal[:,0] = np.ones(len(signal))
signal[:,0] = sin
# signal[0,0] = 1
print(signal)
# f = open("signal1.py", "w")
np.savetxt("signal1.txt",np.int16(signal*2**14), fmt="%d")
np.savetxt("signal2.txt",np.int32(signal*2**14)&0xFFFF, fmt="%04X")
for i in range(2,len(signal)-8):
    fft = np.fft.fft(signal[8*i:8*(i+1),0], n=8)
    plt.stem((fft.imag**2 + fft.real**2))
# plt.plot(fft.real)
# plt.stem(t, signal[:,1])
plt.savefig(f"input_{f}_magnitude.png")
plt.show()
