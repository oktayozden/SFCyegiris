# =============================================================================
#  MODEL 2H-CC  -  Ücretler, fiyatlar ve çatışan talepler eklenmiş Model 2H
#  GitHub deposu: https://github.com/oktayozden/SFCyegiris
# 
#  Çoğu şey model_2h.R ile aynıdır. Farklar sırasıyla şunlardır:
#   - firmalar fiyatı birim emek maliyetine kâr marjı ekleyerek belirler
#   - işçiler ve rantiyeler bir reel ücret hedefler ve nominal ücretlerini uyarlar
#   - istihdam reel çıktıya bağlıdır
#   - kamu harcaması, yatırım ve sermaye REEL olarak tanımlanır
#
#  Denklem numaraları makaledeki denklem numaralarıdır.
#  Çalıştırma:  source("model_2h_cc.R")
# =============================================================================

T <- 100                       # dönem sayısı

# ----- 1. Parametreler -------------------------------------------------------

tau.w <- rep(0.20, T)          # işçilerin vergi oranı
tau.r <- rep(0.20, T)          # rantiyelerin vergi oranı
c0    <- rep(24.44, T)         # rantiyeler: otonom tüketim (reel)
c1    <- 0.70                  # rantiyeler: gelirden tüketim eğilimi
c2    <- 0.04                  # rantiyeler: servetten tüketim eğilimi

phi   <- rep(3/7, T)           # firmaların kâr marjı
i0    <- rep(0, T)             # otonom yatırım (reel)
gamma <- 0.25                  # yatırımın kapasite kullanımına tepkisi
beta  <- 1                     # normal çıktı-sermaye oranı
depr  <- 0.15                  # amortisman oranı

i.cb  <- rep(0.025, T)         # merkez bankasının politika faizi
phi.pro <- 0.005               # bankaların üretici kredisi faizine eklediği marj
phi.con <- 0.015               # bankaların tüketici kredisi faizine eklediği marj
phi.dep <- 0.005               # mevduat faizinden düşülen marj
i.B   <- rep(0.03, T)          # devlet tahvili faizi
rrr   <- 0.20                  # zorunlu karşılık oranı

g.exp <- rep(150, T)           # kamu harcaması (reel)
g.wel <- rep(14.8, T)          # sosyal transferler (reel)

# emek piyasası, ücretler ve fiyatlar
pr     <- rep(25000, T)        # verimlilik: çalışan başına reel çıktı
N.ful  <- 0.044                # işgücü (tam istihdam)
n.w    <- 0.75                 # işçilerin istihdamdaki payı
omega0 <- rep(10000, T)        # işçilerin reel ücret hedefi: otonom terim
omega1 <- 0.20                 #   ... verimliliğe tepki
omega2 <- 1833.337             #   ... istihdam oranına tepki
omega3 <- 0.25                 # işçiler: ücret uyarlama hızı (pazarlık gücü)
rho0   <- rep(9000, T)         # rantiyelerin reel ücret hedefi: otonom terim
rho1   <- 0.24                 #   ... verimliliğe tepki
rho2   <- 5500                 #   ... istihdam oranına tepki
rho3   <- 0.50                 # rantiyeler: ücret uyarlama hızı

# ----- 2. Senaryo ------------------------------------------------------------
#   0 = şok yok (durağan durum, sıfır enflasyon)
#   1 = kâr marjı 0.50'ye yükselir
#   2 = işçiler reel ücret hedefini 500 artırır
#   3 = kamu harcaması + 10 (reel)

if (!exists("scenario")) scenario <- 0
s <- 10:T
if (scenario == 1) phi[s]    <- 0.50
if (scenario == 2) omega0[s] <- 10500
if (scenario == 3) g.exp[s]  <- 160

# ----- 3. Değişkenler --------------------------------------------------------

Y <- y <- C.w <- C.r <- I <- DA <- K <- k <- G.exp <- G.wel <- numeric(T)
WP <- WP.w <- WP.r <- GOS <- NOS <- DIV.nfs <- DIV.fs <- CB.profit <- numeric(T)
YD.w <- YD.r <- TAX.w <- TAX.r <- GDEF <- Vh.r <- numeric(T)
Lpro <- Lcon <- D <- B <- RES <- A <- E.nfs <- E.fs <- numeric(T)
i.Lpro <- i.Lcon <- i.D <- numeric(T)
P <- UC <- N <- N.w <- N.r <- W.w <- W.r <- W.w.T <- W.r.T <- numeric(T)

# ----- 4. Başlangıç değerleri ------------------------------------------------

K[1]    <- 1000 ;  k[1]   <- 1000      # sermaye stoku (nominal ve reel)
Lpro[1] <- 500  ;  Lcon[1]<- 300
D[1]    <- 500  ;  B[1]   <- 300
RES[1]  <- 100  ;  A[1]   <- 100
E.nfs[1]<- 500  ;  E.fs[1]<- 300
Y[1]    <- 1000 ;  y[1]   <- 1000
Vh.r[1] <- D[1] + B[1] + E.nfs[1] + E.fs[1]

P[1]    <- 1
N[1]    <- y[1] / pr[1]                # 0.04
W.w[1]  <- 500 / (n.w * N[1])          # 16666.67
W.r[1]  <- 200 / ((1 - n.w) * N[1])    # 20000
W.w.T[1]<- W.w[1]
W.r.T[1]<- W.r[1]

# ----- 5. Model --------------------------------------------------------------
# --Not: Döngüdeki sıralama önem arz edebilir. Denklem eklediğinizde döngü hata verirse
#        döngü içerisine bir döngü daha yazarak sorunu çözmeyi deneyin.

for (t in 2:T) {

  # --- ücretler ve fiyatlar (yeni blok) ---
  W.w.T[t] <- omega0[t] + omega1*pr[t] + omega2*(N[t-1]/N.ful)          # (28)
  W.r.T[t] <- rho0[t]   + rho1*pr[t]   + rho2*(N[t-1]/N.ful)            # (29)
  W.w[t]   <- W.w[t-1] + omega3 * P[t-1] * (W.w.T[t] - W.w[t-1]/P[t-1]) # (30)
  W.r[t]   <- W.r[t-1] + rho3   * P[t-1] * (W.r.T[t] - W.r[t-1]/P[t-1]) # (31)
  UC[t]    <- (n.w*W.w[t] + (1 - n.w)*W.r[t]) / pr[t]                   # (32)
  P[t]     <- (1 + phi[t]) * UC[t]                                      # (33)

  # faiz oranları
  i.Lpro[t] <- i.cb[t] + phi.pro                                   # (20)
  i.Lcon[t] <- i.cb[t] + phi.con                                   # (21)
  i.D[t]    <- i.cb[t] - phi.dep                                   # (22)

  # yalnızca geçmişe ve fiyat düzeyine bağlı akımlar
  G.exp[t]     <- P[t] * g.exp[t]                                  # (34)
  G.wel[t]     <- P[t] * g.wel[t]                                  # (35)
  DA[t]        <- P[t] * depr * k[t-1]                             # (9')
  I[t]         <- P[t] * (i0[t] + gamma*(y[t-1] - beta*k[t-1]) + depr*k[t-1])  # (8')
  DIV.fs[t]    <- i.Lpro[t]*Lpro[t-1] + i.Lcon[t]*Lcon[t-1] -
                  i.D[t]*D[t-1] - i.cb[t]*A[t-1]                   # (17)
  CB.profit[t] <- i.cb[t] * A[t-1]                                 # (23)

  # çıktı, gelirler ve harcamalar iterasyonla birlikte çözülür
  Y[t] <- Y[t-1]
  for (iteration in 1:1000) {
    Y.old <- Y[t]

    # üretim ve istihdam (yeni)
    y[t]   <- Y[t] / P[t]                                          # (36)
    N[t]   <- y[t] / pr[t]                                         # (37)
    N.w[t] <- n.w * N[t]                                           # (38)
    N.r[t] <- N[t] - N.w[t]                                        # (39)

    # firmalar
    WP.w[t]    <- N.w[t] * W.w[t]                                  # (12')
    WP.r[t]    <- N.r[t] * W.r[t]                                  # (11')
    WP[t]      <- WP.w[t] + WP.r[t]                                # (10')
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
    C.r[t]   <- P[t]*c0[t] + c1*YD.r[t] + c2*Vh.r[t-1]             # (6')

    # çıktı
    Y[t] <- C.w[t] + C.r[t] + I[t] + G.exp[t]                      # (7)

    if (abs(Y[t] - Y.old) < 1e-10) break
  }

  # dönem sonu stokları
  k[t]     <- k[t-1] + (I[t] - DA[t]) / P[t]                       # (40)
  K[t]     <- P[t] * k[t]                                          # (16a')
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
# (bu modelde sermayenin yeniden değerlenmesi, firmaların sahibi olan rantiyelerin sermaye kazancıdır)

revaluation <- c(0, (P[2:T] - P[1:(T-1)]) * k[1:(T-1)])
p <- 2:T
link <- function(NFW, NL) max(abs(NFW[p] - NFW[p-1] - NL[p]))
SF.link <- max(link(NFW.w, NL.w), link(NFW.r, NL.r + revaluation), link(NFW.nfs, NL.nfs - revaluation),
               link(NFW.fs, NL.fs), link(NFW.cb, NL.cb), link(NFW.gov, NL.gov))  # (C3)

cat("Senaryo", scenario, "\n")
cat("(C1) toplam net borç verme, en büyük değer     :", max(abs(NL.total)), "\n")
cat("(C2) toplam net finansal servet, en büyük değer:", max(abs(NFW.total)), "\n")
cat("(C3) stok-akım bağı, en büyük fark             :", SF.link, "\n")
if (max(abs(NL.total), abs(NFW.total), SF.link) > 1e-9 * max(Y)) stop("Model stok-akım tutarlı DEĞİL! Bir sızıntı mevcut!")

# ----- 7. Şekiller -----------------------------------------------------------
# plotly ile etkileşimli şekiller çizmek için paketi yükleyin:  install.packages("plotly")  
# Not:ilk modeli çalıştırırken yüklediyseniz ikinci defa paketi yüklemeye gerek yoktur. 

library(plotly)

infl <- c(NA, P[p]/P[p-1] - 1)             # enflasyon oranı

# bir panel = bir çizgi; başlık panelin üstüne yazılır
panel <- function(x, title) {
  fig <- plot_ly(x = p, y = signif(x[p], 8), type = "scatter", mode = "lines",
                 line = list(color = "black", width = 1.5), name = title)
  layout(fig, annotations = list(text = title, font = list(size = 13), showarrow = FALSE,
                                 x = 0.5, xref = "paper", xanchor = "center",
                                 y = 1.02, yref = "paper", yanchor = "bottom"))
}

figure <- subplot(
  panel(y, "Reel çıktı"),
  panel(infl, "Enflasyon oranı"),
  panel(N/N.ful, "İstihdam oranı"),
  panel(W.w/P, "İşçilerin reel ücreti"),
  panel(W.r/P, "Rantiyelerin reel ücreti"),
  panel(GOS/Y, "Kâr payı"),
  panel(WP.w/Y, "İşçilerin ücret payı"),
  panel(WP.r/Y, "Rantiyelerin ücret payı"),
  panel(YD.w/YD.r, "Gelir paritesi (YD.w / YD.r)"),
  nrows = 3, margin = 0.06)
figure <- layout(figure, showlegend = FALSE, margin = list(t = 60))
print(figure)
