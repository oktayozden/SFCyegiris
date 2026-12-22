# =============================================================================
#  MODEL 2H  -  İki hanehalklı stok-akım tutarlı (SFC) bir giriş modeli
#  GitHub deposu: https://github.com/oktayozden/SFCyegiris
#  Çekirdek model: sabit fiyatlar
#
#  Sektörler: işçiler (w), rantiyeler (r), firmalar (nfs),
#             bankalar (fs), merkez bankası (cb), devlet (gov)
#
#  Denklem numaraları makaledeki denklem numaralarıdır.
#  Çalıştırma:  source("model_2h.R")
# =============================================================================

T <- 100                       # dönem sayısı

# ----- 1. Parametreler -------------------------------------------------------

tau.w <- rep(0.20, T)          # işçilerin vergi oranı
tau.r <- rep(0.20, T)          # rantiyelerin vergi oranı
c0    <- rep(24.44, T)         # rantiyeler: otonom tüketim
c1    <- 0.70                  # rantiyeler: gelirden tüketim eğilimi
c2    <- 0.04                  # rantiyeler: servetten tüketim eğilimi

phi   <- rep(3/7, T)           # firmaların kâr marjı  (ücret payı = 1/(1+phi) = 0.70)
lambda<- 2/7                   # rantiyelerin toplam ücret ödemelerindeki payı
i0    <- rep(0, T)             # otonom yatırım
gamma <- 0.25                  # yatırımın kapasite kullanımına tepkisi
beta  <- 1                     # normal çıktı-sermaye oranı
depr  <- 0.15                  # amortisman oranı

i.cb  <- rep(0.025, T)         # merkez bankasının politika faizi
phi.pro <- 0.005               # bankaların üretici kredisi faizine eklediği marj
phi.con <- 0.015               # bankaların tüketici kredisi faizine eklediği marj
phi.dep <- 0.005               # mevduat faizinden düşülen marj
i.B   <- rep(0.03, T)          # devlet tahvili faizi
rrr   <- 0.20                  # zorunlu karşılık oranı

G.exp <- rep(150, T)           # kamu harcaması
G.wel <- rep(14.8, T)          # sosyal transferler (işçilere transfer)

# ----- 2. Senaryo ------------------------------------------------------------
# `scenario` değişkenine değer atayarak TEK bir senaryo seçin. Şok 10. dönemde başlayacaktır.
#   0 = şok yok (durağan durum)          3 = politika faizi + 2 puan
#   1 = kamu harcaması + 10              4 = rantiyelerden işçilere yeniden dağıtım
#   2 = kâr marjı 0.50'ye yükselir

if (!exists("scenario")) scenario <- 0
s <- 10:T
if (scenario == 1) G.exp[s] <- 160
if (scenario == 2) phi[s]   <- 0.50
if (scenario == 3) i.cb[s]  <- 0.045
if (scenario == 4) { tau.r[s] <- 0.25 ; G.wel[s] <- 14.8 + 18.4 }

# ----- 3. Değişkenler --------------------------------------------------------

Y <- C.w <- C.r <- I <- DA <- K <- numeric(T)
WP <- WP.w <- WP.r <- GOS <- NOS <- DIV.nfs <- DIV.fs <- CB.profit <- numeric(T)
YD.w <- YD.r <- TAX.w <- TAX.r <- GDEF <- Vh.r <- numeric(T)
Lpro <- Lcon <- D <- B <- RES <- A <- E.nfs <- E.fs <- numeric(T)
i.Lpro <- i.Lcon <- i.D <- numeric(T)

# ----- 4. Başlangıç değerleri (bilanço, Tablo 1) -----------------------------

K[1]    <- 1000                # sermaye stoku
Lpro[1] <- 500                 # üretici kredisi
Lcon[1] <- 300                 # tüketici kredisi
D[1]    <- 500                 # mevduat
B[1]    <- 300                 # devlet tahvilleri
RES[1]  <- 100                 # rezervler
A[1]    <- 100                 # avanslar
E.nfs[1]<- 500                 # firmaların özkaynağı
E.fs[1] <- 300                 # bankaların özkaynağı
Y[1]    <- 1000
Vh.r[1] <- D[1] + B[1] + E.nfs[1] + E.fs[1]

# ----- 5. Model --------------------------------------------------------
# --Not: Döngüdeki sıralama önem arz edebilir. Denklem eklediğinizde döngü hata verirse
#        döngü içerisine bir döngü daha yazarak sorunu çözmeyi deneyin.

for (t in 2:T) {

  # faiz oranları
  i.Lpro[t] <- i.cb[t] + phi.pro                                   # (20)
  i.Lcon[t] <- i.cb[t] + phi.con                                   # (21)
  i.D[t]    <- i.cb[t] - phi.dep                                   # (22)

  # yalnızca bir önceki dönemin stoklarına bağlı akımlar
  DA[t]        <- depr * K[t-1]                                    # (9)
  I[t]         <- i0[t] + gamma*(Y[t-1] - beta*K[t-1]) + DA[t]     # (8)
  DIV.fs[t]    <- i.Lpro[t]*Lpro[t-1] + i.Lcon[t]*Lcon[t-1] -
                  i.D[t]*D[t-1] - i.cb[t]*A[t-1]                   # (17)
  CB.profit[t] <- i.cb[t] * A[t-1]                                 # (23)

  # çıktı, gelirler ve harcamalar iterasyonla birlikte çözülür
  Y[t] <- Y[t-1]
  for (iteration in 1:1000) {
    Y.old <- Y[t]

    # firmalar
    WP[t]      <- Y[t] / (1 + phi[t])                              # (10)
    WP.r[t]    <- lambda * WP[t]                                   # (11)
    WP.w[t]    <- WP[t] - WP.r[t]                                  # (12)
    GOS[t]     <- Y[t] - WP[t]                                     # (13)
    NOS[t]     <- GOS[t] - DA[t]                                   # (14)
    DIV.nfs[t] <- NOS[t] - i.Lpro[t]*Lpro[t-1]                     # (15)

    # işçiler
    TAX.w[t] <- tau.w[t] * (WP.w[t] - i.Lcon[t]*Lcon[t-1])         # (2)
    YD.w[t]  <- WP.w[t] - i.Lcon[t]*Lcon[t-1] - TAX.w[t] + G.wel[t]# (1)
    C.w[t]   <- YD.w[t]                                            # (3)

    # rantiyeler
    TAX.r[t] <- tau.r[t] * (WP.r[t] + i.D[t]*D[t-1] + i.B[t]*B[t-1] +
                            DIV.nfs[t] + DIV.fs[t])                # (5)
    YD.r[t]  <- WP.r[t] + i.D[t]*D[t-1] + i.B[t]*B[t-1] +
                DIV.nfs[t] + DIV.fs[t] - TAX.r[t]                  # (4)
    C.r[t]   <- c0[t] + c1*YD.r[t] + c2*Vh.r[t-1]                  # (6)

    # çıktı
    Y[t] <- C.w[t] + C.r[t] + I[t] + G.exp[t]                      # (7)

    if (abs(Y[t] - Y.old) < 1e-10) break
  }

  # dönem sonu stokları
  K[t]     <- K[t-1] - DA[t] + I[t]                                # (16a)
  Lpro[t]  <- Lpro[t-1] + I[t] - DA[t]                             # (16)
  Lcon[t]  <- Lcon[t-1]
  E.nfs[t] <- K[t] - Lpro[t]                                       # (16b)
  E.fs[t]  <- E.fs[t-1]

  GDEF[t]  <- G.exp[t] + G.wel[t] + i.B[t]*B[t-1] -
              TAX.w[t] - TAX.r[t] - CB.profit[t]                   # (24)
  B[t]     <- B[t-1] + GDEF[t]                                     # (25)

  D[t]     <- D[t-1] + (YD.r[t] - C.r[t]) - (B[t] - B[t-1])        # (26)
  Vh.r[t]  <- D[t] + B[t] + E.nfs[t] + E.fs[t]                     # (27)

  RES[t]   <- RES[t-1] + rrr*(D[t] - D[t-1])                       # (18)
  A[t]     <- RES[t]                                               # (19)
}

# ----- 6. Model stok-akım tutarlı mı?  (Bölüm 3.9) ---------------------------

# Her sektörün net borç vermesi = aldıkları eksi harcadıkları
NL.w   <- YD.w - C.w
NL.r   <- YD.r - C.r
NL.nfs <- DA - I                             # kârın tamamı dağıtılır
NL.fs  <- rep(0, T)                          # kârın tamamı dağıtılır
NL.cb  <- rep(0, T)                          # kârın tamamı devlete aktarılır
NL.gov <- -GDEF
NL.total <- NL.w + NL.r + NL.nfs + NL.fs + NL.cb + NL.gov                # (C1)

# Her sektörün net finansal serveti = finansal varlıklar eksi yükümlülükler
NFW.w   <- -Lcon
NFW.r   <- D + B + E.nfs + E.fs
NFW.nfs <- -Lpro - E.nfs
NFW.fs  <- Lpro + Lcon + RES - D - A - E.fs  # artık denklem: sıfır olmalıdır
NFW.cb  <- A - RES
NFW.gov <- -B
NFW.total <- NFW.w + NFW.r + NFW.nfs + NFW.fs + NFW.cb + NFW.gov         # (C2)

# Stok-akım bağı: bir sektörün servetindeki değişim net borç vermesine eşit olmalıdır
p <- 2:T
link <- function(NFW, NL) max(abs(NFW[p] - NFW[p-1] - NL[p]))
SF.link <- max(link(NFW.w, NL.w), link(NFW.r, NL.r), link(NFW.nfs, NL.nfs),
               link(NFW.fs, NL.fs), link(NFW.cb, NL.cb), link(NFW.gov, NL.gov))  # (C3)

cat("Senaryo", scenario, "\n")
cat("(C1) toplam net borç verme, en büyük değer     :", max(abs(NL.total)), "\n")
cat("(C2) toplam net finansal servet, en büyük değer:", max(abs(NFW.total)), "\n")
cat("(C3) stok-akım bağı, en büyük fark             :", SF.link, "\n")
if (max(abs(NL.total), abs(NFW.total), SF.link) > 1e-6) stop("Model stok-akım tutarlı DEĞİL! Bir sızıntı mevcut!")

# ----- 7. Şekiller -----------------------------------------------------------
# plotly ile etkileşimli şekiller çizmek için paketi yükleyin: install.packages("plotly")  (yalnızca bir kez)

library(plotly)

# bir panel = bir çizgi; başlık panelin üstüne yazılır
panel <- function(x, title) {
  fig <- plot_ly(x = p, y = signif(x[p], 8), type = "scatter", mode = "lines",
                 line = list(color = "black", width = 1.5), name = title)
  layout(fig, annotations = list(text = title, font = list(size = 13), showarrow = FALSE,
                                 x = 0.5, xref = "paper", xanchor = "center",
                                 y = 1.02, yref = "paper", yanchor = "bottom"))
}

figure <- subplot(
  panel(Y, "Çıktı"),
  panel(C.w, "İşçilerin tüketimi"),
  panel(C.r, "Rantiyelerin tüketimi"),
  panel(I, "Yatırım"),
  panel(GOS/Y, "Kâr payı"),
  panel(YD.w/YD.r, "Gelir paritesi (YD.w / YD.r)"),
  panel(GDEF, "Bütçe açığı"),
  panel(B, "Devlet tahvilleri"),
  panel(Lpro, "Üretici kredisi"),
  nrows = 3, margin = 0.06)
figure <- layout(figure, showlegend = FALSE, margin = list(t = 60))
print(figure)
