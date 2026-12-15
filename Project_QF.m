
%% ========================================================================
%% ASSIGNMENT DI ADVANCED DERIVATIVES - A.A. 2026/27
%% ========================================================================
% I quesiti sono eseguiti in sequenza con un unico Run.
% Tenere Dataset.xlsx, EUSTX.xlsx e Curves.xlsx nella cartella dello script.
% Le convenzioni e le approssimazioni sono indicate nei singoli quesiti.

clear;      % Eliminiamo le variabili di eventuali esecuzioni precedenti.
clc;        % Puliamo la Command Window.
close all;  % Chiudiamo i grafici precedenti.

%% Dati comuni ai quesiti
% Costruiamo i percorsi a partire dalla cartella dello script.
cartella = fileparts(mfilename('fullpath'));
fileOpzioni = fullfile(cartella,'Dataset.xlsx');
fileStorico = fullfile(cartella,'EUSTX.xlsx');
fileCurve = fullfile(cartella,'Curves.xlsx');

% Dati di mercato dell'assignment. Lo spot delle opzioni (6015.99) è
% distinto dal prezzo di chiusura storico del 24/11/2026 (6032.25).
S0 = 6015.99;
rBloomberg = 2.51448/100;  % Zero rate 1M Bloomberg, in forma decimale.
qDividendi = 0.11/100;     % Dividend yield implicito annuo, in decimali.
t0 = datetime(2026,11,24);
scadenza = datetime(2026,12,18);
GiorniScadenza = days(scadenza-t0);
T_opzioni = GiorniScadenza/365; % ACT/365, capitalizzazione continua.

% Importiamo una sola volta le quotazioni: A:M, righe 4-43.
% Le colonne F e M contengono le volatilità in percentuale.
foglioOpzioni = 'Opzioni EURO STOXX 50';
Dati = readmatrix(fileOpzioni,'Sheet',foglioOpzioni,'Range','A4:M43');
K = Dati(:,1);            % Strike comuni a Call e Put, già crescenti.
C_bid = Dati(:,3);        % Bid Call.
C_ask = Dati(:,4);        % Ask Call.
P_bid = Dati(:,10);       % Bid Put.
P_ask = Dati(:,11);       % Ask Put.
IV_call = Dati(:,6)/100;  % Volatilità implicite Call in decimali.
IV_put = Dati(:,13)/100;  % Volatilità implicite Put in decimali.
K_call = K;
K_put = Dati(:,8);
n = length(K);            % Numero di strike per tipo di opzione.

% Leggiamo le due serie storiche (date e PX_LAST). Le date sono celle Excel
% già formattate come date. La funzione locale ordina i dati in senso crescente.
[dateS,livelliS] = leggiSerie(fileStorico,'EURO STOXX 50','A8:C520');
[dateV,livelliV] = leggiSerie(fileStorico,'VSTOXX','A8:C514');

% Importiamo la curva OIS una sola volta. Il nodo a un mese (terza riga
% dei dati) ha un solo pagamento: D = 1/(1+R*tau), come al punto (viii).
% Calcoliamo subito questo nodo per poterlo usare anche nel punto (iv).
quotazioniOIS = readtable(fileCurve,'Sheet','EUR OIS','Range','A1:M33');
tassoOIS1M = (quotazioniOIS{3,9}+quotazioniOIS{3,10})/200;
dataOIS1M = t0+calmonths(1);
giorniOIS1M = days(dataOIS1M-t0);
scontoOIS1M = 1/(1+tassoOIS1M*giorniOIS1M/360);
rOIS1M = -log(scontoOIS1M)/(giorniOIS1M/365);

% Funzioni della Normale standard: erfc evita la dipendenza dal toolbox
% Statistics; il quantile è l'inversa della funzione di ripartizione.
N = @(x) 0.5*erfc(-x/sqrt(2));
phi = @(x) exp(-x.^2/2)/sqrt(2*pi);
Ninv = @(p) -sqrt(2)*erfcinv(2*p);

%% ========================================================================
%% (i) VINCOLI DI NON ARBITRAGGIO
%% ========================================================================
% Calcoliamo il fattore di sconto e il valore attuale del sottostante.
DF_opzioni = exp(-rBloomberg*T_opzioni);
S_att = S0*exp(-qDividendi*T_opzioni);
% Tolleranza in punti indice per evitare di contare errori di arrotondamento.
tol = 1e-4;
ParametriMercato = table(t0,scadenza,GiorniScadenza,T_opzioni,S0,rBloomberg,qDividendi,DF_opzioni,S_att,tol);
disp('Parametri di mercato:');
disp(ParametriMercato);
% --- CALCOLO DEI PREZZI MID ---
% Il prezzo Mid è definito come la media aritmetica
% tra il prezzo Bid e il prezzo Ask.
% Mid = (Bid + Ask)/2
% Il prezzo Mid rappresenta un prezzo indicativo
% di mercato, non necessariamente negoziabile.

C_mid = (C_bid+C_ask)/2;
P_mid = (P_bid+P_ask)/2;

% Calcolo dello spread Bid-Ask.
% Lo spread rappresenta la differenza tra il prezzo
% al quale possiamo acquistare l'opzione (Ask)
% e quello al quale possiamo venderla (Bid).

C_spread = C_ask-C_bid;
P_spread = P_ask-P_bid;

% Creazione della tabella contenente:
% - Strike
% - Prezzi Bid
% - Prezzi Ask
% - Prezzi Mid
% - Spread Bid-Ask

TabellaPrezzi = table(K, ...
    C_bid,C_ask,C_mid,C_spread, ...
    P_bid,P_ask,P_mid,P_spread);

disp('PREZZI MID DELLE OPZIONI');
disp(TabellaPrezzi);

% --- VERIFICA DEI VINCOLI DI MERTON ---
% I vincoli di Merton stabiliscono i limiti inferiori
% e superiori che devono rispettare i prezzi delle
% opzioni europee in assenza di arbitraggio.
% Per le CALL:
% max(S0*exp(-q*T)-K*exp(-r*T),0)
% <= C <= S0*exp(-q*T)
% Per le PUT:
% max(K*exp(-r*T)-S0*exp(-q*T),0)
% <= P <= K*exp(-r*T)
% LB = Lower Bound (limite inferiore)
% UB = Upper Bound (limite superiore)

% Calcolo del limite inferiore delle Call.
C_LB = max(S_att-K*DF_opzioni,0);

% Calcolo del limite superiore delle Call.
% Il limite superiore è uguale per tutti gli strike.
C_UB = S_att*ones(n,1);

% Calcolo del limite inferiore delle Put.
P_LB = max(K*DF_opzioni-S_att,0);

% Calcolo del limite superiore delle Put.
P_UB = K*DF_opzioni;

% VERIFICA DEI VINCOLI DI MERTON SUI PREZZI MID
% Violazione del limite inferiore delle Call.
Viol_Merton_C_LB = C_mid < C_LB-tol;

% Violazione del limite superiore delle Call.
Viol_Merton_C_UB = C_mid > C_UB+tol;

% Violazione del limite inferiore delle Put.
Viol_Merton_P_LB = P_mid < P_LB-tol;

% Violazione del limite superiore delle Put.
Viol_Merton_P_UB = P_mid > P_UB+tol;

% Le variabili logiche assumono valore:
% 0 = Vincolo rispettato
% 1 = Vincolo violato

% VERIFICA DEI VINCOLI DI MERTON CON IL BID-ASK
% Una violazione del limite inferiore persiste
% se possiamo acquistare l'opzione al prezzo Ask
% a un prezzo inferiore al limite teorico.

Arb_Merton_C_LB = C_ask < C_LB-tol;
Arb_Merton_P_LB = P_ask < P_LB-tol;

% Una violazione del limite superiore persiste
% se possiamo vendere l'opzione al prezzo Bid
% a un prezzo superiore al limite teorico.

Arb_Merton_C_UB = C_bid > C_UB+tol;
Arb_Merton_P_UB = P_bid > P_UB+tol;

% Creazione della tabella dei risultati di Merton.
TabellaMerton = table(K, ...
    C_mid,C_LB,C_UB, ...
    Viol_Merton_C_LB,Viol_Merton_C_UB, ...
    Arb_Merton_C_LB,Arb_Merton_C_UB, ...
    P_mid,P_LB,P_UB, ...
    Viol_Merton_P_LB,Viol_Merton_P_UB, ...
    Arb_Merton_P_LB,Arb_Merton_P_UB);

% --- VERIFICA DEL VINCOLO DI MONOTONICITÀ ---
% Il vincolo di monotonicità descrive come cambia
% il prezzo delle opzioni al variare dello strike,
% mantenendo costanti sottostante e scadenza.
% Per le CALL:
% C(K1) >= C(K2), con K1 < K2
% Il prezzo deve diminuire oppure rimanere costante.
% Per le PUT:
% P(K1) <= P(K2), con K1 < K2
% Il prezzo deve aumentare oppure rimanere costante.

% Selezioniamo coppie di strike consecutivi.
K1 = K(1:end-1);
K2 = K(2:end);

% La funzione diff calcola la differenza tra
% ciascun prezzo Mid e quello precedente.
% Delta_C = C(K2)-C(K1)
% Delta_P = P(K2)-P(K1)

Delta_C = diff(C_mid);
Delta_P = diff(P_mid);

% VERIFICA DELLA monotonicità SUI PREZZI MID
% Per le Call si verifica una violazione
% quando il prezzo aumenta all'aumentare dello strike.
Viol_Mono_C = Delta_C > tol;

% Per le Put si verifica una violazione
% quando il prezzo diminuisce all'aumentare dello strike.
Viol_Mono_P = Delta_P < -tol;

% VERIFICA DELLA monotonicità CON IL BID-ASK
% Strategia relativa alle Call:
% 1. Acquisto della Call con strike inferiore all'Ask.
% 2. Vendita della Call con strike superiore al Bid.
% Il payoff futuro della strategia è non negativo.
% Un margine iniziale positivo segnala quindi
% una potenziale opportunità di arbitraggio.

Margine_Mono_C = C_bid(2:end)-C_ask(1:end-1);

Arb_Mono_C = Margine_Mono_C > tol;

% Strategia relativa alle Put:
% 1. Acquisto della Put con strike superiore all'Ask.
% 2. Vendita della Put con strike inferiore al Bid.

Margine_Mono_P = P_bid(1:end-1)-P_ask(2:end);

Arb_Mono_P = Margine_Mono_P > tol;

% Creazione della tabella della monotonicità.
TabellaMonotonicita = table(K1,K2, ...
    Delta_C,Viol_Mono_C,Margine_Mono_C,Arb_Mono_C, ...
    Delta_P,Viol_Mono_P,Margine_Mono_P,Arb_Mono_P);

% --- VERIFICA DEL VINCOLO DI CONVESSITÀ ---
% Il prezzo delle Call e delle Put deve essere
% una funzione convessa rispetto allo strike.
% Con tre strike equidistanti deve valere:
% V(K1)-2*V(K2)+V(K3) >= 0
% Equivalentemente:
% V(K2) <= (V(K1)+V(K3))/2
% Dove V rappresenta il prezzo della Call o della Put.
% Utilizziamo la formulazione generale, valida
% anche quando gli strike non sono equidistanti.

% Selezioniamo terne di strike consecutivi.
K1_conv = K(1:end-2);
K2_conv = K(2:end-1);
K3_conv = K(3:end);

% Calcolo del peso di interpolazione lambda.
% lambda = (K3-K2)/(K3-K1)
% Quando gli strike sono equidistanti,
% lambda assume valore 0.5.

lambda = (K3_conv-K2_conv)./(K3_conv-K1_conv);

% Calcolo del limite superiore del prezzo
% dell'opzione con strike intermedio.
% V(K2) <= lambda*V(K1)+(1-lambda)*V(K3)

Limite_Conv_C = lambda.*C_mid(1:end-2) + ...
    (1-lambda).*C_mid(3:end);

Limite_Conv_P = lambda.*P_mid(1:end-2) + ...
    (1-lambda).*P_mid(3:end);

% VERIFICA DELLA convessità SUI PREZZI MID
% Calcoliamo il margine di convessità come
% differenza tra il limite teorico e il prezzo Mid
% dell'opzione con strike intermedio.
% Margine positivo = convessità rispettata
% Margine nullo    = convessità rispettata
% Margine negativo = convessità violata

Conv_C = Limite_Conv_C-C_mid(2:end-1);
Conv_P = Limite_Conv_P-P_mid(2:end-1);

% Individuazione delle violazioni.
Viol_Conv_C = Conv_C < -tol;
Viol_Conv_P = Conv_P < -tol;

% VERIFICA DELLA convessità CON IL BID-ASK
% Per verificare se una violazione rappresenta
% una potenziale opportunità di arbitraggio,
% costruiamo un Butterfly Spread normalizzato.
% Con strike equidistanti, la strategia standard
% prevede:
% +1 opzione con strike K1
% -2 opzioni con strike K2
% +1 opzione con strike K3
% Il payoff finale della strategia è sempre
% non negativo.
% Acquistiamo le opzioni esterne ai prezzi Ask
% e vendiamo quelle centrali ai prezzi Bid.

% Costo normalizzato di acquisto delle Call esterne.
Costo_Conv_C = lambda.*C_ask(1:end-2) + ...
    (1-lambda).*C_ask(3:end);

% Costo normalizzato di acquisto delle Put esterne.
Costo_Conv_P = lambda.*P_ask(1:end-2) + ...
    (1-lambda).*P_ask(3:end);

% Calcolo del ricavo netto iniziale della strategia
% normalizzata, considerando i prezzi negoziabili.
% Un margine positivo indica che la violazione
% persiste anche considerando il Bid-Ask.
% Con strike equidistanti, moltiplicando il margine
% per 2 otteniamo quello del Butterfly Spread
% standard, prima del moltiplicatore del contratto.

Margine_Conv_C = C_bid(2:end-1)-Costo_Conv_C;
Margine_Conv_P = P_bid(2:end-1)-Costo_Conv_P;

% Individuazione dei potenziali arbitraggi.
Arb_Conv_C = Margine_Conv_C > tol;
Arb_Conv_P = Margine_Conv_P > tol;

% Creazione della tabella della convessità.
TabellaConvessita = table( ...
    K1_conv,K2_conv,K3_conv,lambda, ...
    Conv_C,Viol_Conv_C,Margine_Conv_C,Arb_Conv_C, ...
    Conv_P,Viol_Conv_P,Margine_Conv_P,Arb_Conv_P);

% --- VERIFICA DELLA PARITÀ PUT-CALL ---
% La parità Put-Call stabilisce una relazione
% tra il prezzo di una Call e quello di una Put
% europee aventi lo stesso sottostante,
% lo stesso strike e la stessa scadenza.
% C(K)-P(K) = S0*exp(-q*T)-K*exp(-r*T)

% Calcolo del membro sinistro della relazione.
% Utilizziamo i prezzi Mid osservati sul mercato.
Parita_Mercato = C_mid-P_mid;

% Calcolo del membro destro della relazione.
% Rappresenta il valore teorico della differenza
% tra il prezzo della Call e quello della Put.
Parita_Teorica = S_att-K*DF_opzioni;

% Calcolo dello scostamento dalla parità teorica.
% Errore positivo:
% La Call è relativamente cara rispetto alla Put.
% Errore negativo:
% La Call è relativamente economica rispetto alla Put.
% Errore nullo:
% La parità Put-Call è rispettata.

Errore_Parita = Parita_Mercato-Parita_Teorica;

% Individuazione delle violazioni sui prezzi Mid.
Viol_Parita = abs(Errore_Parita) > tol;

% VERIFICA DELLA parità PUT-CALL CON IL BID-ASK
% Poiche' i prezzi Mid non sono necessariamente
% negoziabili, costruiamo un intervallo utilizzando
% i prezzi effettivi di acquisto e di vendita.
% Limite inferiore:
% Call Bid - Put Ask
% Limite superiore:
% Call Ask - Put Bid
% In assenza di violazioni persistenti, il valore
% teorico deve essere compreso tra questi due limiti.

Parita_LB = C_bid-P_ask;
Parita_UB = C_ask-P_bid;

% La violazione persiste al Bid-Ask se il valore
% teorico è inferiore al limite inferiore
% oppure superiore al limite superiore.

Arb_Parita = (Parita_Teorica < Parita_LB-tol) | ...
             (Parita_Teorica > Parita_UB+tol);

% Calcolo del margine rispetto all'intervallo Bid-Ask.
% Margine positivo:
% Il valore teorico è esterno all'intervallo.
% Margine negativo:
% Il valore teorico è interno all'intervallo.
% Il margine non considera eventuali costi
% di replica del sottostante e di finanziamento.

Margine_Parita = max( ...
    Parita_LB-Parita_Teorica, ...
    Parita_Teorica-Parita_UB);

% Creazione di una variabile contenente
% l'interpretazione della verifica Bid-Ask.

Direzione_Parita = repmat( ...
    "Compatibile con Bid-Ask",n,1);

% Il valore teorico è superiore al limite superiore.
Direzione_Parita(Parita_Teorica > Parita_UB+tol) = ...
    "Call relativamente economica";

% Il valore teorico è inferiore al limite inferiore.
Direzione_Parita(Parita_Teorica < Parita_LB-tol) = ...
    "Call relativamente cara";

% Creazione della tabella della parità Put-Call.
TabellaParita = table(K,C_mid,P_mid, ...
    Parita_Mercato,Parita_Teorica,Errore_Parita, ...
    Parita_LB,Parita_UB,Viol_Parita, ...
    Margine_Parita,Arb_Parita,Direzione_Parita);

% --- CREAZIONE DELLA TABELLA RIEPILOGATIVA ---
% In questa sezione sintetizziamo tutti i risultati
% ottenuti nelle verifiche precedenti.
% La funzione sum applicata a una variabile logica
% conta il numero di valori uguali a 1.
% Possiamo quindi utilizzarla per contare
% il numero di violazioni di ciascun vincolo.

% Definizione dei vincoli analizzati.
Vincolo = [
    "Merton inferiore Call";
    "Merton superiore Call";
    "Merton inferiore Put";
    "Merton superiore Put";
    "Monotonicita Call";
    "Monotonicita Put";
    "Convessita Call";
    "Convessita Put";
    "Parita Put-Call"
];

% Numero totale di verifiche effettuate.
% Merton: n verifiche per ciascun limite.
% monotonicità: n-1 coppie di strike consecutivi.
% convessità: n-2 terne di strike consecutivi.
% parità Put-Call: n coppie Call-Put.

NumeroVerifiche = [
    n;
    n;
    n;
    n;
    n-1;
    n-1;
    n-2;
    n-2;
    n
];

% Numero di violazioni teoriche riscontrate
% utilizzando i prezzi Mid.

ViolazioniMid = [
    sum(Viol_Merton_C_LB);
    sum(Viol_Merton_C_UB);
    sum(Viol_Merton_P_LB);
    sum(Viol_Merton_P_UB);
    sum(Viol_Mono_C);
    sum(Viol_Mono_P);
    sum(Viol_Conv_C);
    sum(Viol_Conv_P);
    sum(Viol_Parita)
];

% Numero di violazioni persistenti anche
% utilizzando i prezzi Bid e Ask.
% Queste violazioni rappresentano potenziali
% opportunità di arbitraggio, non necessariamente
% opportunità effettivamente realizzabili.

PotenzialiArbitraggi = [
    sum(Arb_Merton_C_LB);
    sum(Arb_Merton_C_UB);
    sum(Arb_Merton_P_LB);
    sum(Arb_Merton_P_UB);
    sum(Arb_Mono_C);
    sum(Arb_Mono_P);
    sum(Arb_Conv_C);
    sum(Arb_Conv_P);
    sum(Arb_Parita)
];

% Calcolo delle violazioni teoriche che scompaiono
% considerando il Bid-Ask nelle singole verifiche.
% Tali violazioni sono presenti sui prezzi Mid,
% ma non producono un margine iniziale
% strettamente positivo nella strategia analizzata.

ViolazioniAssorbite = ViolazioniMid-PotenzialiArbitraggi;

% Calcolo del numero di verifiche rispettate
% utilizzando i prezzi Mid.
VincoliRispettati = NumeroVerifiche-ViolazioniMid;

% Calcolo della percentuale di violazioni
% rispetto al numero complessivo di verifiche.
PercentualeViolazioni = ...
    100*ViolazioniMid./NumeroVerifiche;

% Creazione della tabella riepilogativa finale.
Riepilogo = table(Vincolo,NumeroVerifiche, ...
    VincoliRispettati,ViolazioniMid, ...
    ViolazioniAssorbite,PotenzialiArbitraggi, ...
    PercentualeViolazioni);

% --- ESTRAZIONE DELLE VIOLAZIONI ---
% Creiamo delle tabelle specifiche contenenti
% solamente le righe in cui sono state individuate
% violazioni dei vincoli di non arbitraggio.
% In questo modo possiamo individuare facilmente
% gli strike in corrispondenza delle anomalie.

% Violazioni dei vincoli di Merton.
ViolazioniMerton = TabellaMerton( ...
    Viol_Merton_C_LB | Viol_Merton_C_UB | ...
    Viol_Merton_P_LB | Viol_Merton_P_UB,:);

% Violazioni della monotonicità.
ViolazioniMonotonicita = TabellaMonotonicita( ...
    Viol_Mono_C | Viol_Mono_P,:);

% Violazioni della convessità.
ViolazioniConvessita = TabellaConvessita( ...
    Viol_Conv_C | Viol_Conv_P,:);

% Violazioni della parità Put-Call sui prezzi Mid.
ViolazioniParita = TabellaParita(Viol_Parita,:);

% Violazioni della parità Put-Call persistenti
% anche considerando il Bid-Ask.
ArbitraggiParita = TabellaParita(Arb_Parita,:);

% --- VISUALIZZAZIONE DEI RISULTATI ---
% Visualizzazione della tabella riepilogativa.

disp('Riepilogo dei vincoli di non arbitraggio:');
disp(Riepilogo);

% Stampa dei risultati complessivi.
fprintf('\nNumero totale di verifiche: %d\n', ...
    sum(NumeroVerifiche));

fprintf('Vincoli rispettati sui Mid: %d\n', ...
    sum(VincoliRispettati));

fprintf('Violazioni teoriche sui Mid: %d\n', ...
    sum(ViolazioniMid));

fprintf('Violazioni assorbite dal Bid-Ask: %d\n', ...
    sum(ViolazioniAssorbite));

fprintf('Violazioni persistenti al Bid-Ask: %d\n', ...
    sum(PotenzialiArbitraggi));

% Visualizzazione delle singole violazioni.

disp(' ');
disp('VIOLAZIONI DEI VINCOLI DI MERTON');
disp(ViolazioniMerton);

disp(' ');
disp('VIOLAZIONI DELLA MONOTONICITA');
disp(ViolazioniMonotonicita);

disp(' ');
disp('VIOLAZIONI DELLA CONVESSITA');
disp(ViolazioniConvessita);

disp(' ');
disp('VIOLAZIONI DELLA PARITA PUT-CALL');
disp(ViolazioniParita);

disp(' ');
disp('VIOLAZIONI PUT-CALL PERSISTENTI AL BID-ASK');
disp(ArbitraggiParita);

% --- GRAFICO DEI PREZZI MID ---
% Rappresentiamo i prezzi Mid delle Call e delle Put
% in funzione dello strike.
% Il grafico permette di osservare visivamente
% il comportamento dei prezzi delle opzioni.
% In particolare, ci aspettiamo che:
% - I prezzi delle Call siano decrescenti.
% - I prezzi delle Put siano crescenti.
% - Entrambe le curve siano convesse.

figure('Name','Prezzi Mid','Color','w');

% Rappresentazione dei prezzi Mid delle Call.
plot(K,C_mid,'b-o','LineWidth',1.5, ...
    'MarkerSize',4);

hold on;

% Rappresentazione dei prezzi Mid delle Put.
plot(K,P_mid,'r-o','LineWidth',1.5, ...
    'MarkerSize',4);

% Definizione delle etichette degli assi.
xlabel('Strike');
ylabel('Prezzo Mid in punti indice');

% Definizione del titolo del grafico.
title('Prezzi Mid delle opzioni EURO STOXX 50');

% Inserimento della legenda.
legend('Call','Put','Location','best');

% Inserimento della griglia.
grid on;

hold off;

% --- GRAFICO DELLA CONVESSITÀ ---
% Rappresentiamo graficamente i margini
% di convessità delle Call e delle Put.
% I margini positivi o nulli indicano il rispetto
% del vincolo di convessità.
% I margini negativi indicano una violazione.
% Evidenziamo in rosso le violazioni individuate
% sui prezzi Mid.

figure('Name','Convessità','Color','w');

% GRAFICO DELLA convessità DELLE CALL
% Suddividiamo la figura in due grafici verticali.
subplot(2,1,1);

% Rappresentazione dei margini di convessità
% delle opzioni Call.
barreCall = bar(K2_conv,Conv_C);

% Assegniamo un colore a ciascuna barra.
barreCall.FaceColor = 'flat';

% Colore blu per i vincoli rispettati.
barreCall.CData = repmat([0.20 0.45 0.75],n-2,1);

% Colore rosso per le violazioni.
barreCall.CData(Viol_Conv_C,:) = ...
    repmat([0.85 0.15 0.15],sum(Viol_Conv_C),1);

hold on;

% La linea orizzontale a zero separa
% i margini positivi da quelli negativi.
yline(0,'k--','LineWidth',1.5);

xlabel('Strike centrale');
ylabel('Margine di convessita');

title('Verifica della convessità delle Call');

grid on;

hold off;

% GRAFICO DELLA convessità DELLE PUT
subplot(2,1,2);

% Rappresentazione dei margini di convessità
% delle opzioni Put.
barrePut = bar(K2_conv,Conv_P);

% Assegnazione dei colori alle barre.
barrePut.FaceColor = 'flat';

% Colore blu per i vincoli rispettati.
barrePut.CData = repmat([0.20 0.45 0.75],n-2,1);

% Colore rosso per le violazioni.
barrePut.CData(Viol_Conv_P,:) = ...
    repmat([0.85 0.15 0.15],sum(Viol_Conv_P),1);

hold on;

% Inserimento della linea orizzontale a zero.
yline(0,'k--','LineWidth',1.5);

xlabel('Strike centrale');
ylabel('Margine di convessita');

title('Verifica della convessità delle Put');

grid on;

hold off;

%% ========================================================================
%% (ii) VOLATILITÀ IMPLICITA E PREZZO BLACK-SCHOLES
%% ========================================================================
% Strike della Call europea da valutare.
K_target = 6200;
% --- UNIONE DELLE VOLATILITÀ IMPLICITE CALL E PUT ---
% Utilizziamo tutte le volatilità implicite
% valide delle Call e delle Put disponibili nel dataset.

K_all = [K_call; K_put];
IV_all = [IV_call; IV_put];

% Ordiniamo le osservazioni in funzione dello strike.
[K_all, ordineSmile] = sort(K_all);
IV_all = IV_all(ordineSmile);

% --- INTERPOLAZIONE QUADRATICA DELLE VOLATILITÀ ---
% Vogliamo stimare una funzione quadratica della forma:
% sigma(K) = a*K^2 + b*K + c
% Per migliorare la stabilità numerica del fitting,
% utilizziamo una trasformazione lineare dello strike:
% x = (K - S0)/1000
% La funzione rimane comunque quadratica rispetto a K.

x_all = (K_all - S0) / 1000;

% La funzione polyfit stima i coefficienti del polinomio
% di secondo grado attraverso il metodo dei minimi quadrati.
polinomioSmile = polyfit(x_all, IV_all, 2);

% Costruiamo una griglia fitta di strike per rappresentare
% graficamente la curva interpolata.
K_grid = linspace(min(K_all), max(K_all), 1000)';

% Trasformiamo anche gli strike della griglia.
x_grid = (K_grid - S0) / 1000;

% Valutiamo il polinomio quadratico sulla griglia.
IV_interp = polyval(polinomioSmile, x_grid);

% --- VOLATILITÀ IMPLICITA PER LO STRIKE K = 6200 ---
% Trasformiamo lo strike dell'opzione da valutare.
x_target = (K_target - S0) / 1000;

% Calcoliamo la volatilità implicita interpolata.
% Utilizziamo quella stimata dalla parabola e non
% direttamente quella osservata nel dataset.
sigma_target = polyval(polinomioSmile, x_target);

% --- GRAFICO DEL VOLATILITY SMILE ---
figure('Name', 'Volatility Smile', 'Color', 'w');

% Rappresentiamo le volatilità implicite delle Call.
scatter(K_call, IV_call*100, 40, 'b', 'filled');

hold on;

% Rappresentiamo le volatilità implicite delle Put.
scatter(K_put, IV_put*100, 40, 'r', 'filled');

% Rappresentiamo la curva quadratica interpolata.
plot(K_grid, IV_interp*100, 'k-', 'LineWidth', 2);

% Evidenziamo la volatilità interpolata per K = 6200.
plot(K_target, sigma_target*100, 'd', ...
    'MarkerSize', 10, ...
    'MarkerFaceColor', 'g', ...
    'MarkerEdgeColor', 'k');

% Aggiungiamo una linea verticale in corrispondenza
% dello strike dell'opzione da valutare.
xline(K_target, '--', 'K = 6200', ...
    'HandleVisibility', 'off');

% Impostiamo titolo, assi e legenda.
title('Volatility Smile - EURO STOXX 50');

xlabel('Strike K (punti indice)');
ylabel('Volatilità implicita (%)');

legend('Call osservate', ...
       'Put osservate', ...
       'Interpolazione quadratica', ...
       'Volatilita interpolata K = 6200', ...
       'Location', 'best');

grid on;
box on;
hold off;

% --- PREZZO BLACK-SCHOLES DELLA CALL EUROPEA ---
% Utilizziamo la formula di Black-Scholes-Merton
% in presenza di un dividend yield continuo.
% C = S0*exp(-qDividendi*T_opzioni)*N(d1) - K*exp(-rBloomberg*T_opzioni)*N(d2)

% Calcoliamo d1.
d1_target = (log(S0/K_target) + ...
    (rBloomberg - qDividendi + sigma_target^2/2)*T_opzioni) / ...
    (sigma_target*sqrt(T_opzioni));

% Calcoliamo d2.
d2_target = d1_target - sigma_target*sqrt(T_opzioni);

% Calcoliamo il prezzo teorico della Call europea.
C_target = S0*exp(-qDividendi*T_opzioni)*N(d1_target) ...
    - K_target*exp(-rBloomberg*T_opzioni)*N(d2_target);

fprintf('Prezzo teorico della Call: C(K=6200) = %.4f punti indice\n', ...
    C_target);

%% ========================================================================
%% (iii) DISTRIBUZIONE RISK-NEUTRAL - METODO DI SHIMKO
%% ========================================================================
% --- SELEZIONE DELLE SOLE OPZIONI OTM ---
% Le Call sono OTM quando lo strike è maggiore
% del prezzo spot.
idx_call_OTM = K_call > S0;

% Le Put sono OTM quando lo strike è minore
% del prezzo spot.
idx_put_OTM = K_put < S0;

% Selezioniamo gli strike e le volatilità delle Call OTM.
K_call_OTM = K_call(idx_call_OTM);
IV_call_OTM = IV_call(idx_call_OTM);

% Selezioniamo gli strike e le volatilità delle Put OTM.
K_put_OTM = K_put(idx_put_OTM);
IV_put_OTM = IV_put(idx_put_OTM);

% Uniamo esclusivamente le osservazioni OTM.
K_OTM = [K_put_OTM; K_call_OTM];
IV_OTM = [IV_put_OTM; IV_call_OTM];

% Ordiniamo le osservazioni per strike crescente.
[K_OTM, idx_OTM] = sort(K_OTM);
IV_OTM = IV_OTM(idx_OTM);

% --- INTERPOLAZIONE QUADRATICA DELLE VOLATILITÀ OTM ---
% Ripetiamo il fitting quadratico utilizzando solamente
% le volatilità implicite delle opzioni OTM.
% sigma_OTM(x) = a_OTM*x^2 + b_OTM*x + c_OTM
% dove x = (K-S0)/1000.

x_OTM = (K_OTM - S0) / 1000;

polinomioOTM = polyfit(x_OTM, IV_OTM, 2);

% --- COSTRUZIONE DI UNA GRIGLIA FITTA DI STRIKE ---
% Creiamo una griglia con distanza pari a un punto indice
% tra due strike consecutivi.
% Limitiamo inizialmente la griglia all'intervallo
% degli strike effettivamente osservati.

passoStrike = 1;

K_dense = (min(K_OTM):passoStrike:max(K_OTM))';

% Trasformiamo gli strike per valutare il polinomio.
x_dense = (K_dense - S0) / 1000;

% Calcoliamo la volatilità interpolata per ogni strike.
sigma_dense = polyval(polinomioOTM, x_dense);

% --- CALCOLO DEI PREZZI TEORICI DELLE CALL ---
% Per ogni strike della griglia utilizziamo Black-Scholes
% con la corrispondente volatilità implicita interpolata.
% Anche quando la volatilità proviene da una Put OTM,
% possiamo utilizzarla per valutare una Call europea
% coerentemente con la put-call parity.

d1_dense = (log(S0./K_dense) + ...
    (rBloomberg-qDividendi+sigma_dense.^2/2).*T_opzioni) ./ ...
    (sigma_dense.*sqrt(T_opzioni));

d2_dense = d1_dense - sigma_dense.*sqrt(T_opzioni);

% Calcoliamo i prezzi teorici delle Call.
C_dense = S0*exp(-qDividendi*T_opzioni).*N(d1_dense) ...
- K_dense.*exp(-rBloomberg*T_opzioni).*N(d2_dense);

% --- DERIVATE NUMERICHE DEL PREZZO CALL (DIFFERENZE FINITE) ---
% Approssimiamo la derivata prima e la derivata seconda
% del prezzo della Call rispetto allo strike tramite il
% metodo delle differenze finite centrali.
% Poiche' utilizziamo i punti adiacenti (i-1 e i+1),
% la griglia risultante esclude il primo e l'ultimo punto.

K_mid = K_dense(2:end-1);

% Derivata prima numerica C'(K).
C_prime = (C_dense(3:end) - C_dense(1:end-2)) / (2*passoStrike);

% Derivata seconda numerica C''(K).
C_second = (C_dense(3:end) - 2*C_dense(2:end-1) + C_dense(1:end-2)) / (passoStrike^2);

% --- DENSITÀ E FUNZIONE DI RIPARTIZIONE RISK-NEUTRAL ---
% Secondo il risultato di Breeden-Litzenberger:
% f_Q(K) = exp(rBloomberg*T_opzioni) * C''(K)
f_Q = exp(rBloomberg*T_opzioni) .* C_second;

% La funzione di ripartizione è data da:
% F_Q(K) = 1 + exp(rBloomberg*T_opzioni) * C'(K)
CDF_Q = 1 + exp(rBloomberg*T_opzioni) .* C_prime;

% Il raccordo richiede densità positive e probabilità interne a (0,1).

% --- COSTRUZIONE DELLE CODE LOGNORMALI DI SHIMKO ---
% La densità ricavata fino a questo punto è definita
% solamente nell'intervallo interno K_mid.
% Il metodo originale di Shimko completa la distribuzione
% utilizzando due code lognormali:
% - una coda sinistra sotto lo strike minimo;
% - una coda destra sopra lo strike massimo.
% Le code devono raccordarsi alla parte centrale
% rispettando la continuita' della densità e della
% funzione di ripartizione.

% Estremi dell'intervallo interno.
K_L = K_mid(1);
K_R = K_mid(end);

% Valori della funzione di ripartizione agli estremi.
P_L = CDF_Q(1);
P_R = CDF_Q(end);

% Valori della densità agli estremi.
f_L = f_Q(1);
f_R = f_Q(end);

% Calcoliamo i quantili della normale standard
% corrispondenti alle probabilità agli estremi.
z_L = Ninv(P_L);
z_R = Ninv(P_R);

% Stimiamo i parametri di dispersione delle code.
tau_L = phi(z_L)/(K_L*f_L);
tau_R = phi(z_R)/(K_R*f_R);

% Stimiamo i parametri di posizione delle code.
mu_L = log(K_L) - tau_L*z_L;
mu_R = log(K_R) - tau_R*z_R;

% Definiamo la funzione di densità lognormale.
lognormal_pdf = @(s,mu,tau) ...
    exp(-0.5.*((log(s)-mu)./tau).^2) ./ ...
    (s.*tau.*sqrt(2*pi));

% Determiniamo gli estremi del grafico utilizzando
% quantili molto bassi e molto elevati.
% La distribuzione teorica si estende da zero a infinito.
K_plot_min = exp(mu_L + tau_L*Ninv(0.0001));
K_plot_max = exp(mu_R + tau_R*Ninv(0.9999));

% Creiamo le griglie delle due code.
K_left = linspace(K_plot_min, K_L, 500)';
K_right = linspace(K_R, K_plot_max, 500)';

% Calcoliamo le densità lognormali nelle due code.
f_left = lognormal_pdf(K_left, mu_L, tau_L);
f_right = lognormal_pdf(K_right, mu_R, tau_R);

% --- GRAFICO DELLA DENSITÀ RISK-NEUTRAL ---
figure('Name', 'Densita Risk-Neutral', 'Color', 'w');

% Rappresentiamo la parte centrale della densità,
% stimata mediante le volatilità implicite OTM.
plot(K_mid, f_Q, 'b-', 'LineWidth', 2.5);

hold on;

% Rappresentiamo la coda sinistra lognormale.
plot(K_left, f_left, 'b--', 'LineWidth', 1.8);

% Rappresentiamo la coda destra lognormale.
plot(K_right, f_right, 'b--', 'LineWidth', 1.8, ...
    'HandleVisibility', 'off');

% Evidenziamo il valore spot dell'indice.
xline(S0, 'r--', 'LineWidth', 1.5);

% Indichiamo gli estremi dell'intervallo osservato.
xline(K_L, ':', 'HandleVisibility', 'off');
xline(K_R, ':', 'HandleVisibility', 'off');

% Impostiamo titolo, assi e legenda.
title('Distribuzione Risk-Neutral - Metodo di Shimko');

xlabel('Valore del sottostante a scadenza S_T');
ylabel('Densità risk-neutral');

legend('Densita stimata dalle opzioni OTM', ...
       'Code lognormali', ...
       'Prezzo spot', ...
       'Location', 'best');

grid on;
box on;
hold off;

%% ========================================================================
%% (iv) VALUTAZIONE MONTE CARLO DI UNA CALL EUROPEA
%% ========================================================================
% Impostiamo lo strike e la volatilità assegnati dalla consegna.
K_MC = 6250;
sigmaMC = 0.10;
M = 20000;
z95 = Ninv(0.975); % Quantile per l'intervallo di confidenza al 95%.
D_MC = exp(-rOIS1M*T_opzioni);

% Riutilizziamo il polinomio del punto (ii) per lo strike 6250.
x6250 = (K_MC-S0)/1000;
sigmaInterp = polyval(polinomioSmile,x6250);
% --- DUE BENCHMARK BLACK-SCHOLES CON DIVIDEND YIELD ---
% Il primo usa sigmaMC=10%, coerente con il processo simulato.
% Il secondo usa la volatilità interpolata, come richiesto dalla consegna.
CBS10 = prezzoBS(S0,K_MC,T_opzioni,rOIS1M,qDividendi,sigmaMC);
CBSinterp = prezzoBS(S0,K_MC,T_opzioni,rOIS1M,qDividendi,sigmaInterp);
fprintf('Volatilita interpolata: %.6f%%\n',100*sigmaInterp);
fprintf('Black-Scholes (10%%): %.6f\n',CBS10);
fprintf('Black-Scholes (interpolata): %.6f\n',CBSinterp);

% --- MONTE CARLO STANDARD E CONVERGENZA ---
% Simulazione esatta del valore terminale del GBM sotto Q.
% Non occorre discretizzare le traiettorie per una Call europea.
% Usiamo sottocampioni annidati per osservare la convergenza.
rng(42,'twister');
numeriSimulazioni = [1000;5000;10000;20000;100000];
Z = randn(max(numeriSimulazioni),1);
% Simuliamo direttamente il valore finale del GBM, senza passi intermedi.
driftMC = (rOIS1M-qDividendi-sigmaMC^2/2)*T_opzioni;
diffusioneMC = sigmaMC*sqrt(T_opzioni);
ST = S0*exp(driftMC+diffusioneMC*Z);
% Calcoliamo i payoff della Call e li scontiamo alla data iniziale.
Y = D_MC*max(ST-K_MC,0);
risultatiMC = zeros(numel(numeriSimulazioni),4);
for j = 1:numel(numeriSimulazioni)
    risultatiMC(j,:) = statisticheMC(Y(1:numeriSimulazioni(j)),z95);
end
Convergenza = array2table([numeriSimulazioni,risultatiMC], 'VariableNames', ...
    {'M','Prezzo','ICinf','ICsup','AmpiezzaIC'});
disp(Convergenza);

% --- VARIABILI ANTITETICHE: M/2 COPPIE, M PAYOFF TOTALI ---
% Per ogni normale Z generiamo anche -Z. Le coppie sono indipendenti,
% ma i due payoff della stessa coppia non lo sono.
% L'IC va calcolato sulle M/2 medie di coppia, NON sui M payoff separati.
shockAntitetici = Z(1:M/2);
ST_positivo = S0*exp(driftMC+diffusioneMC*shockAntitetici);
ST_negativo = S0*exp(driftMC-diffusioneMC*shockAntitetici);
payoffPositivo = D_MC*max(ST_positivo-K_MC,0);
payoffNegativo = D_MC*max(ST_negativo-K_MC,0);
payoffAntitetici = (payoffPositivo+payoffNegativo)/2;
risAnti = statisticheMC(payoffAntitetici,z95);

% --- VARIABILE DI CONTROLLO: ST NON SCONTATO ---
% Il suo valore atteso sotto Q è noto esattamente: S0*exp((rOIS1M-qDividendi)*T_opzioni).
% Il coefficiente ottimale è Cov(Y,ST)/Var(ST), stimato sul campione.
controlloST = ST(1:M);
payoffBase = Y(1:M);
mediaTeoricaST = S0*exp((rOIS1M-qDividendi)*T_opzioni);
matriceCovarianza = cov(payoffBase,controlloST);
beta = matriceCovarianza(1,2)/matriceCovarianza(2,2);
payoffControllo = payoffBase - beta*(controlloST-mediaTeoricaST);
% IC asintotico basato sui payoff corretti, con beta stimato sul campione.
risCV = statisticheMC(payoffControllo,z95);
risBase = statisticheMC(payoffBase,z95);
risultatiMetodi = [risBase;risAnti;risCV];
Riduzione = 100*(1-risultatiMetodi(:,4)/risultatiMetodi(1,4));
Metodi = array2table([risultatiMetodi,Riduzione], 'VariableNames', ...
    {'Prezzo','ICinf','ICsup','AmpiezzaIC','RiduzioneAmpiezza_pct'}, ...
    'RowNames',{'Standard','Antitetiche','Controllo'});
fprintf('E_Q[ST] = %.6f; beta = %.6f\n',mediaTeoricaST,beta);
disp(Metodi);

% --- GRAFICO CONVERGENZA VERSO IL BENCHMARK COERENTE ---
% Asse logaritmico: le numerosità hanno ordini di grandezza diversi.
figure('Name','Figura 5: Convergenza Monte Carlo', ...
    'NumberTitle','off','Color','w');

errorbar(numeriSimulazioni,risultatiMC(:,1),risultatiMC(:,1)-risultatiMC(:,2),risultatiMC(:,3)-risultatiMC(:,1), ...
    'o-','LineWidth',1.4); hold on;

yline(CBS10,'--','Black-Scholes (10%)','LineWidth',1.4);

set(gca,'XScale','log','XTick',numeriSimulazioni);
grid on;

xlabel('Numero di simulazioni');
ylabel('Prezzo (punti indice)');
title('Convergenza Monte Carlo e IC al 95%');

% Il benchmark di mercato è molto distante, quindi non è inserito qui:
% non rappresenta il limite del Monte Carlo a volatilità 10%.

% --- GRAFICO DEL CONFRONTO DEI TRE INTERVALLI A M=20.000 ---
figure('Name','Figura 6: Confronto Intervalli di Confidenza', ...
    'NumberTitle','off','Color','w');

errorbar(1:3,risultatiMetodi(:,1),risultatiMetodi(:,1)-risultatiMetodi(:,2),risultatiMetodi(:,3)-risultatiMetodi(:,1), ...
    'o','LineWidth',1.6,'MarkerSize',7);

hold on;

yline(CBS10,'--','Black-Scholes (10%)');

set(gca,'XTick',1:3, ...
    'XTickLabel',{'Standard','Antitetiche','Controllo'});

xlim([0.5 3.5]);
grid on;

ylabel('Prezzo (punti indice)');
title('Confronto IC 95% - 20.000 payoff');

%% ========================================================================
%% (v) CALCOLO DEL VSTOXX
%% ========================================================================
% Manteniamo la formula semplificata adottata nel codice originale:
% selezione OTM rispetto allo spot, senza correzione forward/strike.
% Riutilizziamo strike e prezzi mid del punto (i).
KCall = K_call;
KPut = K_put;
PCall = C_mid;
PPut = P_mid;
% --- SELEZIONE DELLE OPZIONI OUT-OF-THE-MONEY ---
% Manteniamo l'impostazione del codice originale:
% Put con K <= S0 e Call con K > S0.
% La formula completa VIX/VSTOXX utilizza invece il forward per
% determinare K0; qui si conserva l'approssimazione basata sullo spot.

idxPut = KPut <= S0;
idxCall = KCall > S0;

KPutOTM = KPut(idxPut);
KCallOTM = KCall(idxCall);

PPutOTM = PPut(idxPut);
PCallOTM = PCall(idxCall);

StrikeQuote = [KPutOTM; KCallOTM];
OTM = [PPutOTM; PCallOTM];

TipoOpzione = [repmat("Put", numel(KPutOTM), 1); ...
               repmat("Call", numel(KCallOTM), 1)];

% --- ORDINAMENTO DEGLI STRIKE ---
[StrikeQuote, ordine] = sort(StrikeQuote);
OTM = OTM(ordine);
TipoOpzione = TipoOpzione(ordine);

% --- CALCOLO DELLA VARIANZA IMPLICITA ---
% Formula semplificata mantenuta dal codice originale:
% Varianza = (2/T_opzioni) * somma_i [DeltaK_i/K_i^2 * Q(K_i)]
% DeltaK_i = K_(i+1) - K_i
% Q(K_i)   = prezzo mid dell'opzione OTM associata allo strike K_i.
% Nota: questa è la versione semplificata adottata nel codice iniziale;
% non include la correzione forward/strike della formula standard VIX.

deltaK = diff(StrikeQuote);
strikeContributi = StrikeQuote(1:end-1);
PrezziOTM = OTM(1:end-1);
TipoOTM = TipoOpzione(1:end-1);

Contributi = (deltaK ./ (strikeContributi.^2)) .* PrezziOTM;
Sommatoria = sum(Contributi);

Varianza = (2/T_opzioni) * Sommatoria;

VSTOXX_stimato = 100 * sqrt(Varianza);

% Il dato ufficiale è disponibile esattamente il 24/11/2026.
% Le serie storiche sono già ordinate nel blocco dei dati comuni.
rigaVSTOXX = find(dateV == t0); % Riga della data di valutazione.
DataBloomberg = dateV(rigaVSTOXX);
VSTOXX_Bloomberg = livelliV(rigaVSTOXX);
% --- CONFRONTO TRA VSTOXX STIMATO E UFFICIALE ---
Differenza = VSTOXX_stimato - VSTOXX_Bloomberg;
Differenza_assoluta = abs(Differenza);
Scostamento_percentuale = ...
    100 * Differenza / VSTOXX_Bloomberg;

% --- TABELLA DEI CONTRIBUTI DELLE OPZIONI OTM ---
Tabella_OTM = table( ...
    strikeContributi, ...
    TipoOTM, ...
    PrezziOTM, ...
    deltaK, ...
    Contributi, ...
    'VariableNames', ...
    {'Strike','Tipo','Prezzo_Mid','DeltaK','Contributo'});

% --- TABELLA RIEPILOGATIVA ---
RisultatiVSTOXX = table( ...
    t0, ...
    DataBloomberg, ...
    S0, ...
    GiorniScadenza, ...
    T_opzioni, ...
    VSTOXX_stimato, ...
    VSTOXX_Bloomberg, ...
    Differenza, ...
    Differenza_assoluta, ...
    Scostamento_percentuale, ...
    'VariableNames', ...
    {'DataOpzioni','DataVSTOXX','Spot','GiorniScadenza','T_opzioni', ...
     'VSTOXX_Stimato','VSTOXX_Bloomberg','Differenza', ...
     'Differenza_Assoluta','Scostamento_Percentuale'});

% Mostriamo la stima, il valore Bloomberg e i singoli contributi OTM.
disp('Risultati VSTOXX:');
disp(RisultatiVSTOXX);
disp(Tabella_OTM);
% --- GRAFICO DI CONFRONTO ---
figure('Name','Figura 7: Confronto VSTOXX','NumberTitle','off','Color','w');

bar([VSTOXX_stimato, VSTOXX_Bloomberg]);
set(gca, 'XTick', 1:2, ...
         'XTickLabel', {'VSTOXX stimato','VSTOXX Bloomberg'});
ylabel('Punti di volatilità');
title('Confronto VSTOXX stimato e ufficiale');
grid on;
box on;

%% ========================================================================
%% (vi) LEVERAGE EFFECT E MODELLO DI VASICEK
%% ========================================================================
% Vasicek viene stimato sui livelli del VSTOXX (punti di volatilità).
% I log-rendimenti si usano per leverage effect e descrittive azionarie.
% Tutti i rendimenti nei calcoli sono decimali; nei grafici sono percentuali.
% Stima storica sotto P, non sotto la misura risk-neutral Q.

% Riutilizziamo le serie storiche ordinate e limitiamo le osservazioni a t0.
% Le due serie terminano entrambe il 24/11/2026.
S = livelliS(dateS<=t0);
I = livelliV(dateV<=t0);
dateS = dateS(dateS<=t0);
dateV = dateV(dateV<=t0);
% --- CALCOLO DEI LOG-RENDIMENTI ---
% r_t = log(P_t/P_{t-1}). diff(log(P)) implementa questa formula.
% Le serie originali vengono mantenute per la stima VSTOXX e per le
% statistiche dell'indice azionario, senza perdere osservazioni valide.
rS = diff(log(S));
% Per lo scatterplot si allineano PRIMA i livelli sulle date comuni:
% in questo modo ciascuna coppia di rendimenti copre lo stesso intervallo.
% Le sei date presenti solo nello STOXX vengono escluse dallo scatterplot.
[dateComuni,iS,iV] = intersect(dateS,dateV);
rScom = diff(log(S(iS)));
rVcom = diff(log(I(iV)));
fprintf('Rendimenti comuni: %d | EURO STOXX 50: %d | VSTOXX: %d\n', ...
    numel(rScom),numel(rS),numel(I)-1);

% --- SCATTERPLOT E LEVERAGE EFFECT ---
% Ogni punto rappresenta una coppia di log-rendimenti sullo stesso intervallo.
% Pearson misura il segno e l'intensità della relazione lineare.
C = corrcoef(rScom,rVcom);
correlazioneLeverage = C(1,2);
% Retta dei minimi quadrati: rV = intercetta + pendenza*rS.
rettaLeverage = polyfit(rScom,rVcom,1);
xRetta = linspace(min(rScom),max(rScom),200);
figure('Name','Leverage effect','Color','w');
scatter(100*rScom,100*rVcom,19,'filled'); hold on;
plot(100*xRetta,100*polyval(rettaLeverage,xRetta),'r','LineWidth',1.8);
xline(0,':','HandleVisibility','off'); yline(0,':','HandleVisibility','off');
xlabel('Log-rendimenti EURO STOXX 50 (%)');
ylabel('Log-rendimenti VSTOXX (%)');
title(sprintf('Leverage effect - correlazione = %.4f',correlazioneLeverage));
legend('Osservazioni','Retta di regressione','Location','best'); grid on; hold off;
fprintf('\n--- LEVERAGE EFFECT ---\n');
fprintf('Correlazione Pearson: %.6f\nPendenza: %.6f\n',correlazioneLeverage,rettaLeverage(1));
% Correlazione negativa: risultati coerenti con il leverage effect.
% La relazione contemporanea non dimostra causalità o asimmetria.

% --- STIMA ESATTA DEL MODELLO DI VASICEK SUI LIVELLI VSTOXX ---
% dV = kappa*(theta-V)*dtStorico + eta*dW.
% V è il livello osservato dell'indice VSTOXX in punti di volatilità.
% Non si dividono i livelli per 100.
% La griglia temporale è in tempo di mercato: 252 sedute per anno.
dtStorico = 1/252;
V = I;
V0 = V(end); % ultimo livello osservato alla data t0

% La soluzione esatta è:
% V_{t+dtStorico} = theta + (V_t-theta)*exp(-kappa*dtStorico) + epsilon.
% epsilon ~ N(0,varInnovazioni), varInnovazioni=eta^2/(2*kappa)*(1-exp(-2*kappa*dtStorico)).
% Si riscrive come AR(1): V_{t+dtStorico}=intercettaVasicek+coeffAR*V_t+epsilon,
% con intercettaVasicek=theta*(1-coeffAR) e coeffAR=exp(-kappa*dtStorico).
% Stimiamo intercettaVasicek e coeffAR mediante minimi quadrati; sotto l'ipotesi di
% innovazioni gaussiane iid, si tratta della MLE condizionata al primo dato.
regressori = [ones(numel(V)-1,1), V(1:end-1)];
livelliSuccessivi = V(2:end);
% L'operatore \ risolve il sistema ai minimi quadrati per stimare i coefficienti.
coeff = regressori\livelliSuccessivi;
intercettaVasicek = coeff(1);
coeffAR = coeff(2);
residui = livelliSuccessivi-regressori*coeff;
% Varianza MLE degli shock: somma dei quadrati / numero di transizioni.
varInnovazioni = mean(residui.^2);

% Inversione delle relazioni tra i parametri discreti e continui.
kappa = -log(coeffAR)/dtStorico;
theta = intercettaVasicek/(1-coeffAR);
eta = sqrt(2*kappa*varInnovazioni/(1-coeffAR^2));
% kappa: velocità di ritorno alla media (1/anno).
% theta: livello di equilibrio (punti di volatilità).
% eta: intensità degli shock (punti di volatilità / radice di anno).
% Half-life: giorni necessari per dimezzare lo scostamento medio da theta.
halfLife = log(2)/kappa/dtStorico;
% Deviazione standard della distribuzione stazionaria.
sdLungoPeriodo = eta/sqrt(2*kappa);
ParametriVasicek = table(intercettaVasicek,coeffAR,varInnovazioni,kappa,theta,eta,halfLife,sdLungoPeriodo, ...
    'VariableNames',{'intercettaVasicek','coeffAR','VarInnovazioni','Kappa','Theta_punti', ...
    'Eta','HalfLife_giorni','DevStdStazionaria_punti'});
fprintf('\n--- PARAMETRI VASICEK: TRANSIZIONE ESATTA ---\n');
disp(ParametriVasicek);
fprintf('Ultimo livello VSTOXX: %.6f punti\n',V0);
fprintf('Numero di livelli: %d | Transizioni: %d\n',numel(V),numel(livelliSuccessivi));

% --- DISTRIBUZIONI CONDIZIONATE A 1, 5 E 20 GIORNI ---
% V_{t0+orizzontiAnni} | V_{t0} ~ N(media,varianza).
% orizzontiAnni è espresso in anni di negoziazione, coerentemente con dtStorico.
% Le distribuzioni riguardano il livello futuro del VSTOXX, non il suo
% rendimento cumulato e non la volatilità realizzata dell'EURO STOXX 50.
orizzontiGiorni = [1;5;20];
orizzontiAnni = orizzontiGiorni*dtStorico;
mediaCond = theta+(V0-theta).*exp(-kappa*orizzontiAnni);
% Calcoliamo la varianza condizionata dalla formula esatta di Vasicek.
varCond = eta^2/(2*kappa)*(1-exp(-2*kappa*orizzontiAnni));
sdCond = sqrt(varCond); % Deviazione standard condizionata.
% Intervalli previsivi centrali al 95% della Normale, a parametri fissati.
% Non sono intervalli di confidenza dei parametri stimati.
z95 = sqrt(2)*erfinv(0.95);
limInf = mediaCond-z95*sdCond;
limSup = mediaCond+z95*sdCond;
Previsioni = table(orizzontiGiorni,mediaCond,varCond,sdCond,limInf,limSup, ...
    'VariableNames',{'Giorni','Media_punti','Varianza_punti2', ...
    'DevStd_punti','LimInf95_punti','LimSup95_punti'});
fprintf('\n--- DISTRIBUZIONI CONDIZIONATE DEL VSTOXX ---\n');
disp(Previsioni);
% Le previsioni sono sotto P (stima storica). Il supporto della Normale
% include anche livelli negativi: questo è un limite di Vasicek.

% --- GRAFICO DELLE DENSITÀ CONDIZIONATE ---
% Si rappresentano le tre Normali usando la formula della densità,
% senza normpdf e senza simulazione Monte Carlo: la legge è nota.
% Asse x e deviazioni standard sono già in punti di volatilità.
graficoDensita(orizzontiGiorni,mediaCond,sdCond, ...
    'Vasicek sui livelli - distribuzioni condizionate');

% --- DISTRIBUZIONE CAMPIONARIA EURO STOXX 50 ---
% L'indice azionario non viene modellato mediante Vasicek.
% Si usano tutti i rendimenti della sua serie originale.
% Asimmetria e curtosi sono calcolate come momenti centrali standardizzati
% empirici (non corretti per bias); la curtosi della Normale è pari a 3.
muS = mean(rS);
sdS = std(rS,0);
centrati = rS-muS;
m2 = mean(centrati.^2);
asimmetria = mean(centrati.^3)/m2^(3/2);
curtosi = mean(centrati.^4)/m2^2;
StatisticheStoxx = table(numel(rS),100*muS,100*median(rS),100*sdS, ...
    100*min(rS),100*max(rS),asimmetria,curtosi,curtosi-3, ...
    'VariableNames',{'N','Media_pct','Mediana_pct','DevStd_pct','Min_pct', ...
    'Max_pct','Asimmetria','Curtosi','EccessoCurtosi'});
fprintf('\n--- STATISTICHE EURO STOXX 50 ---\n'); disp(StatisticheStoxx);
% Istogramma normalizzato come densità e confronto con una Normale
% avente media e deviazione standard campionarie. Non si presume normalità.
figure('Name','Distribuzione EURO STOXX 50','Color','w');
histogram(100*rS,'Normalization','pdf','NumBins',35); hold on;
x = linspace(100*min(rS),100*max(rS),500);
f = exp(-0.5*((x-100*muS)/(100*sdS)).^2)/(sqrt(2*pi)*100*sdS);
plot(x,f,'r','LineWidth',1.8);
xlabel('Log-rendimento EURO STOXX 50 (%)'); ylabel('Densità');
title('Distribuzione campionaria dei log-rendimenti');
legend('Distribuzione empirica','Normale di confronto','Location','best');
grid on; hold off;

%% ========================================================================
%% (vii) DISTRIBUZIONE DELLE VARIAZIONI DELL’EURIBOR 6 MESI
%% ========================================================================
% Le date sono nella colonna A e i fixing percentuali nella colonna B.
% La prima data A7 contiene una formula Bloomberg: il valore osservato
% nel file è 23/11/2026 (indicato anche nell'intestazione End Date).
% Leggiamo le date statiche dalla riga 8 e ricostruiamo solo la prima.
rawFixing = readcell(fileCurve,'Sheet','FIXING EURIBOR 6M','Range','A8:A516');
dateFixing = NaT(510,1);
dateFixing(1) = datetime(2026,11,23);
for i = 1:509
    dateFixing(i+1) = rawFixing{i,1};
end
fixingPct = readmatrix(fileCurve,'Sheet','FIXING EURIBOR 6M','Range','B7:B516');
% Ordiniamo le date e i fixing dal più vecchio al più recente.
[dateFixing,ordineFixing] = sort(dateFixing);
fixingPct = fixingPct(ordineFixing);
% --- VARIAZIONI CONSECUTIVE IN PUNTI BASE ---
% Bloomberg esporta lo storico dal giorno più recente al più remoto.
% Dopo il riordino, diff calcola L(t) - L(t-1) tra fixing osservati
% consecutivi. Il lunedì si confronta con il venerdì se il venerdì
% è l'ultimo giorno di pubblicazione precedente.
% Un punto percentuale vale 100 punti base (pb). Ad esempio, da 3.043%
% a 3.071% la variazione è +2.8 pb. round elimina residui numerici
% molto più piccoli della precisione disponibile nel foglio.
variazioniPB = round(100 * diff(fixingPct), 8);
variazioni = table(dateFixing(2:end), variazioniPB, ...
    'VariableNames', {'Data', 'Delta_Euribor_6M_pb'});

% --- STIMA DELLA NORMALE PER MASSIMA VEROSIMIGLIANZA ---
% La media stimata è la media osservata. La varianza MLE divide per n.
muN = mean(variazioniPB);
centrate = variazioniPB - muN;
varN = mean(centrate.^2);
sigmaN = sqrt(varN);

% --- STIMA DELLA VARIANCE GAMMA CON IL METODO DEI MOMENTI ---
% La parametrizzazione della densità fornita equivale a
% X = posizioneVG + driftVG*G + sigma*sqrt(G)*Z, con G ~ Gamma(formaVG, scala 1),
% Z ~ N(0,1) e G indipendente da Z. G mescola Normali con media e
% varianza condizionate a G. La funzione generatrice dei cumulanti è
% K(t) = posizioneVG*t - formaVG*log(1 - driftVG*t - sigma^2*t^2/2).
% Posto rapportoVG = driftVG/sqrt(driftVG^2 + sigma^2), derivando K(t) si ottengono:
% media = posizioneVG + formaVG*driftVG, varianza = formaVG*(driftVG^2 + sigma^2),
% asimmetria = (3*rapportoVG - rapportoVG^3)/sqrt(formaVG),
% eccesso di curtosi = (3 + 6*rapportoVG^2 - 3*rapportoVG^4)/formaVG.
% Si usano i momenti empirici con denominatore n per tutte le potenze.
% Il metodo dei momenti evita di valutare la log-verosimiglianza in una
% posizione in cui la densità VG può divergere (variazioniPB = posizioneVG se formaVG <= 1/2).

variazioniStandardizzate = centrate / sigmaN;
asimmetria = mean(variazioniStandardizzate.^3);
eccessoCurtosi = mean(variazioniStandardizzate.^4) - 3;

% Dividendo l'asimmetria per la radice dell'eccesso di curtosi si
% elimina formaVG. Si risolve la sola equazione in rapportoVG, poi si ricavano
% nell'ordine formaVG, driftVG, sigma e posizioneVG. |rapportoVG| < 1 garantisce sigma > 0.
rapporto = asimmetria / sqrt(eccessoCurtosi);
curtosiNumeratore = @(rapportoVG) 3 + 6*rapportoVG.^2 - 3*rapportoVG.^4;
equazione = @(rapportoVG) (3*rapportoVG - rapportoVG.^3)./sqrt(curtosiNumeratore(rapportoVG)) - rapporto;
rapportoVG = fzero(equazione, [-1, 1]);
formaVG = curtosiNumeratore(rapportoVG) / eccessoCurtosi;
scala = sqrt(varN / formaVG);
driftVG = rapportoVG * scala;
sigmaVG = scala * sqrt(1 - rapportoVG^2);
posizioneVG = muN - formaVG*driftVG;

fprintf('Fixing utilizzati: %d, dal %s al %s\n', numel(dateFixing), ...
    string(dateFixing(1), 'dd/MM/yyyy'), string(dateFixing(end), 'dd/MM/yyyy'));
fprintf('Variazioni: %d\n', height(variazioni));
fprintf('Normale MLE: media = %.6f pb, deviazione standard = %.6f pb\n', ...
    muN, sigmaN);
fprintf('Asimmetria empirica = %.6f, eccesso di curtosi = %.6f\n', ...
    asimmetria, eccessoCurtosi);
fprintf('VG (momenti): posizioneVG = %.6f pb, driftVG = %.6f pb, sigma = %.6f pb, formaVG = %.6f\n', ...
    posizioneVG, driftVG, sigmaVG, formaVG);

% --- ISTOGRAMMA E DENSITÀ STIMATE ---
% L'istogramma ha area totale 1, quindi è confrontabile con le densità.
% I bordi sono centrati sui multipli interi di 1 pb. La griglia con
% passo uniforme rappresenta la VG su scala confrontabile con le barre.
ampiezza = 1;
bordi = (floor(min(variazioniPB)) - 0.5):ampiezza:(ceil(max(variazioniPB)) + 0.5);
griglia = linspace(bordi(1), bordi(end), 2500);
pdfN = exp(-0.5 * ((griglia - muN)/sigmaN).^2) / (sigmaN*sqrt(2*pi));
pdfVG = densita_VG(griglia, posizioneVG, driftVG, sigmaVG, formaVG);

% Se formaVG <= 1/2, la densità diverge nel punto posizioneVG. Si interrompe il
% tracciato in quel punto, lasciando intatte le due parti della curva.
if formaVG <= 0.5
    [griglia, ordineGrafico] = sort([griglia, posizioneVG]);
    pdfVG = [pdfVG, NaN];
    pdfVG = pdfVG(ordineGrafico);
    pdfVG(~isfinite(pdfVG)) = NaN;
    pdfN = exp(-0.5 * ((griglia - muN)/sigmaN).^2) / (sigmaN*sqrt(2*pi));
end

figure('Color', 'w', 'Name', 'Distribuzione delle variazioni Euribor 6M');
histogram(variazioniPB, bordi, 'Normalization', 'pdf', ...
    'FaceColor', [0.68, 0.75, 0.83], 'EdgeColor', 'white');
hold on
plot(griglia, pdfN, '--', 'Color', [0.12, 0.32, 0.63], 'LineWidth', 2);
plot(griglia, pdfVG, '-', 'Color', [0.76, 0.28, 0.16], 'LineWidth', 2);
xlabel('Variazione giornaliera dell''Euribor 6M (pb)');
ylabel('Densità (1/pb)');
title('Variazioni giornaliere dell''Euribor 6 mesi');
legend('Istogramma empirico', 'Normale (MLE)', 'Variance Gamma (momenti)', ...
    'Location', 'northeast');
xlim(bordi([1, end]));
grid on
hold off

%% ========================================================================
%% (viii) BOOTSTRAPPING DELLA CURVA EUR OIS
%% ========================================================================
% Riutilizziamo le quotazioni importate all'inizio dello script.
durataOIS = quotazioniOIS{:,1};
unitaOIS = upper(strtrim(string(quotazioniOIS{:,2})));
bid = quotazioniOIS{:,9};
ask = quotazioniOIS{:,10};
% I tassi mid sono trasformati da percentuali a decimali.
tassiSwap = (bid+ask)/200;
% Data comune t0 = 24/11/2026; il foglio OIS non riporta la data.
% Assumiamo partenza immediata e nessun aggiustamento per festività.
dateOIS = repmat(t0,height(quotazioniOIS),1);
mesi = zeros(height(quotazioniOIS),1);
for i=1:height(quotazioniOIS)
    switch unitaOIS(i)
        case 'WK'
            dateOIS(i)=t0+caldays(7*durataOIS(i));
        case 'MO'
            mesi(i)=durataOIS(i);
            dateOIS(i)=t0+calmonths(durataOIS(i));
        case 'YR'
            mesi(i)=12*durataOIS(i);
            dateOIS(i)=t0+calyears(durataOIS(i));
    end
end
[dateOIS,ordineOIS]=sort(dateOIS);
durataOIS = durataOIS(ordineOIS);
unitaOIS = unitaOIS(ordineOIS);
tassiSwap = tassiSwap(ordineOIS);
mesi = mesi(ordineOIS);
% ACT/365 per la scadenza degli zero rate, come yearfrac(...,3).
scadenzeOISAnni = days(dateOIS-t0)/365;
% ACT/360 per il calcolo degli interessi, come yearfrac(...,2).
tau = days(dateOIS-t0)/360;
scontiOIS = nan(size(tassiSwap));

% --- BOOTSTRAPPING PER SCADENZE FINO A UN ANNO ---
% Un solo pagamento alla scadenza: tassiSwap*tau*scontiOIS = 1-scontiOIS.
% Il confronto tra date evita di escludere un OIS 1Y in un anno bisestile.
scadenzeBrevi = dateOIS<=t0+calyears(1);
scontiOIS(scadenzeBrevi)=1./(1+tassiSwap(scadenzeBrevi).*tau(scadenzeBrevi));

% --- GRIGLIA ANNUALE E INTERPOLAZIONE DEI PAR SWAP RATE ---
% La frequenza è annuale (Freq=1 nel dataset). Per gli swap pluriennali
% servono i discount factor a TUTTE le date di pagamento annuali.
% Escludiamo il nodo 18M dalla griglia annuale: non è una cedola dei 2Y,3Y,...
scadenzeAnnuali = mesi>=12 & mod(mesi,12)==0;
anniOsservati=mesi(scadenzeAnnuali)/12;
anni=(1:max(anniOsservati))';
% Interpoliamo i tassi swap (non gli zero rate) solo tra nodi osservati.
tassiAnnuali=interp1(anniOsservati,tassiSwap(scadenzeAnnuali),anni,'linear');
dateAnn=t0+calyears(anni);
% Frazioni ACT/360 di ciascun singolo periodo cedolare annuale.
alpha=days(diff([t0;dateAnn]))/360;
scontiAnnuali=nan(size(anni));
scontiAnnuali(1)=scontiOIS(mesi==12);

% --- BOOTSTRAPPING RICORSIVO DELLE SCADENZE ANNUALI ---
% Formula della lezione: D_n = (1-R_n*sum(alpha_k*D_k))/(1+R_n*alpha_n).
% Utilizziamo soltanto le date di pagamento annuali, non tutti i nodi di mercato.
for anno=2:length(anni)
    PVprecedenti=sum(alpha(1:anno-1).*scontiAnnuali(1:anno-1));
    scontiAnnuali(anno)=(1-tassiAnnuali(anno)*PVprecedenti)/(1+tassiAnnuali(anno)*alpha(anno));
end
scontiOIS(scadenzeAnnuali)=scontiAnnuali(anniOsservati);

% --- BOOTSTRAPPING DEL NODO 18 MESI (EVENTUALI ALTRI NODI NON INTERI) ---
% Assumiamo pagamenti annuali a partire da t0 e uno stub finale.
% Ad esempio 18M: pagamento a 1Y e pagamento a 18M (periodo di 6 mesi).
% Questo nodo è conservato nella curva ma non entra nelle cedole dei 2Y,3Y,...
% Identifichiamo le scadenze non intere (qui 18 mesi).
indiciStub = find(~scadenzeBrevi & ~scadenzeAnnuali);
for j = 1:length(indiciStub)
    i = indiciStub(j);
    anno=floor(mesi(i)/12);
    alphaStub=days(dateOIS(i)-dateAnn(anno))/360;
    PVprecedenti=sum(alpha(1:anno).*scontiAnnuali(1:anno));
    scontiOIS(i)=(1-tassiSwap(i)*PVprecedenti)/(1+tassiSwap(i)*alphaStub);
end

% --- CALCOLO DEGLI ZERO RATE A CAPITALIZZAZIONE CONTINUA ---
% D(t0,T)=exp(-z(t0,T)*T), da cui z=-log(D)/T, con T in ACT/365.
zeroRate=-log(scontiOIS)./scadenzeOISAnni;

% --- TABELLA DEI RISULTATI AI NODI DI MERCATO ---
% Tassi in percentuale; fattori di sconto in forma decimale.
Scadenza=string(durataOIS)+unitaOIS;
RisultatiOIS=table(Scadenza,dateOIS,scadenzeOISAnni,100*tassiSwap,scontiOIS,100*zeroRate,...
    'VariableNames',{'Scadenza','Data','Maturity_ACT365','OIS_Mid_pct',...
    'DiscountFactor','ZeroRate_pct'});
disp(RisultatiOIS);

% --- STRUTTURA DISCCURVE, IN ANALOGIA CON LA FUNZIONE DELLA DOCENTE ---
% Inseriamo anche i nodi annuali ottenuti con interpolazione dei par rate.
% Non duplichiamo le date annuali già osservate nel dataset.
extra=~ismember(dateAnn,dateOIS);
[nodiOIS,ordineNodi]=sort([dateOIS;dateAnn(extra)]);
scontiCompleti = [scontiOIS;scontiAnnuali(extra)];
scontiCompleti = scontiCompleti(ordineNodi);
tempiCompleti=days(nodiOIS-t0)/365;
zeroCompleti=-log(scontiCompleti)./tempiCompleti;
discCurve.knots=[t0;nodiOIS];
discCurve.discounts=[1;scontiCompleti];
% Lo zero rate a t0 non è definito dalla formula (0/0): usiamo NaN.
discCurve.rates=[NaN;zeroCompleti];

% --- GRAFICO DELLA CURVA ZERO RATE ---
% Rappresentiamo i nodi con una linea e segnaliamo quelli osservati con marker.
figure('Color','w','Name','Zero rate curve EUR OIS');
plot(tempiCompleti,100*zeroCompleti,'b-','LineWidth',1.5); hold on;
plot(scadenzeOISAnni,100*zeroRate,'bo','MarkerSize',4,'MarkerFaceColor','b');
grid on; xlabel('Scadenza (anni, ACT/365)'); ylabel('Zero rate (%)');
title('EUR OIS - Zero rate curve');
legend('Curva ai nodi','Nodi di mercato','Location','best');

% --- GRAFICO DELLA DISCOUNT CURVE ---
% Alla data di riferimento il fattore di sconto vale 1 per definizione.
figure('Color','w','Name','Discount curve EUR OIS');
plot([0;tempiCompleti],[1;scontiCompleti],'b-','LineWidth',1.5); hold on;
plot(scadenzeOISAnni,scontiOIS,'bo','MarkerSize',4,'MarkerFaceColor','b');
grid on; xlabel('Scadenza (anni, ACT/365)'); ylabel('Discount factor');
title('EUR OIS - Discount curve');
legend('Curva ai nodi','Nodi di mercato','Location','best');

% La curva è disponibile in memoria per i quesiti (ix)-(xi).
% creazione file excel
writetable(RisultatiOIS,fullfile(cartella,'Bonds.xlsx'));

%% ========================================================================
%% (ix) BOOTSTRAPPING DELLA CURVA DI DEFAULT DAI CDS
%% ========================================================================
% CONVENZIONI / APPROSSIMAZIONI (da dichiarare nel report):
%  - Recovery rate costante R = 40%; hazard rate costante a tratti tra le scadenze CDS.
%  - probabilità sotto la misura risk-neutral Q.
%  - Premium leg: cedole trimestrali alle date IMM (20/03, 20/06, 20/09, 20/12),
%    NON aggiustate per festivi/weekend; accrual ACT/360; primo periodo da t0
%    (pricing "clean", senza rateo del periodo in corso).
%  - Accrued premium e default leg: approssimazione MIDPOINT (default a metà periodo,
%    sconto alla data media del periodo, rateo = metà della cedola del periodo).
%  - Tempo per hazard/survival: ACT/365 (come gli zero rate OIS).
%  - Sconto: curva EUR OIS del punto 8, interpolazione lineare degli zero rate.

% Il foglio SPREAD CDS contiene otto scadenze. Le date sono già date Excel.
datiCDS = readcell(fileCurve,'Sheet','SPREAD CDS','Range','A2:F9');
cds_dates = NaT(8,1);
spreads_bps = zeros(8,1);
for i = 1:8
    cds_dates(i) = datiCDS{i,1};
    spreads_bps(i) = datiCDS{i,2};
end
% Ordiniamo le scadenze dal contratto più breve a quello più lungo.
[cds_dates,ordineCDS] = sort(cds_dates);
spreads_bps = spreads_bps(ordineCDS);
spreads_dec = spreads_bps/10000;
n_cds = numel(cds_dates);
% La probabilità Bloomberg (colonna F) è espressa come frazione.
pd_bbg = 100*str2double(string(datiCDS(ordineCDS,6)));
R_recovery = 0.40;
% --- GRIGLIA DI PAGAMENTO TRIMESTRALE (DATE IMM: 20 MAR/GIU/SET/DIC) ---
yrs = (year(t0):year(max(cds_dates))+1)';
[Y, M] = meshgrid(yrs, [3 6 9 12]);
imm = sort(datetime(Y(:), M(:), 20*ones(numel(Y),1)));
pay_grid = imm(imm > t0 & imm <= max(cds_dates));

% --- BOOTSTRAP RICORSIVO DEGLI HAZARD RATE ---
known_dates    = NaT(n_cds + 1, 1);  % preallocazione nodi (t0 + n_cds scadenze)
known_dates(1) = t0;
known_lambdas  = zeros(n_cds, 1);    % preallocazione hazard rate
lambdas        = zeros(n_cds, 1);
fz_opt         = optimset('TolX', 1e-12);

% Per ogni CDS cerchiamo il nuovo hazard che azzera la differenza tra
% valore attuale dei premi e della protezione, tenendo fissi i tratti noti.
for k = 1:n_cds
    T_k   = cds_dates(k);
    pay_k = pay_grid(pay_grid <= T_k);

    % Passiamo solo le porzioni già popolate (1:k per le date, 1:k-1 per i lambda)
    npv_fun = @(lam) calc_cds_npv(lam, spreads_dec(k), pay_k, ...
        known_dates(1:k), known_lambdas(1:k-1), t0, R_recovery, discCurve);

    % fzero trova numericamente la radice nell'intervallo indicato.
    lambdas(k) = fzero(npv_fun, [1e-6, 0.5], fz_opt);

    % Scriviamo direttamente nell'indice preallocato invece di concatenare.
    known_dates(k + 1) = T_k;
    known_lambdas(k)   = lambdas(k);
end

% Ricaviamo la probabilità di sopravvivenza e quella cumulativa di default.
survival_probs = calc_S_tilde(cds_dates, known_dates, known_lambdas, t0);
default_probs  = 1 - survival_probs;

% --- TABELLA E GRAFICI ---
Maturity_anni = days(cds_dates - t0) / 365;

Tabella_CDS = table(string(cds_dates,'dd/MM/yyyy'), Maturity_anni, spreads_bps, ...
    100*lambdas, 100*survival_probs, 100*default_probs, pd_bbg, ...
    'VariableNames', {'Scadenza','Maturity_ACT365','Spread_bps','HazardRate_pct', ...
    'SurvivalProb_pct','DefaultProb_pct','DefaultProb_Bloomberg_pct'});

disp(' ');
disp(' RISULTATI BOOTSTRAP CDS UNICREDIT');
disp(Tabella_CDS);

% probabilità RISK-NEUTRAL (SURVIVAL & DEFAULT)
figure('Name', 'Probabilita Risk-Neutral UniCredit', 'Color', 'w');

plot([0; Maturity_anni], 100*[1; survival_probs], '-ob', ...
    'LineWidth', 1.5, 'MarkerSize', 4, 'DisplayName', 'Survival S~(t)');
hold on;
plot([0; Maturity_anni], 100*[0; default_probs], '-sr', ...
    'LineWidth', 1.5, 'MarkerSize', 4, 'DisplayName', 'Default F(t)');

xlabel('Scadenza (anni, ACT/365)');
ylabel('Probabilità (%)');
title('UniCredit - Probabilità risk-neutral (Q)');
legend('Location', 'best');
grid on;
box on;
hold off;

% HAZARD RATE COSTANTE A TRATTI
figure('Name', 'Hazard Rate UniCredit', 'Color', 'w');

stairs([0; Maturity_anni], 100*[lambdas; lambdas(end)], ...
    'b-', 'LineWidth', 1.5);

xlabel('Scadenza (anni, ACT/365)');
ylabel('Hazard rate (%)');
title('Hazard rate costante a tratti - UniCredit');
grid on;
box on;

%% ========================================================================
%% (x) PREZZO DEL BOND CREDIT-SENSITIVE E CALLABLE
%% ========================================================================
% CONVENZIONI E APPROSSIMAZIONI (da dichiarare nel report):
%  - Sottostante: EURO STOXX 50, GBM sotto Q con r costante = zero rate 1M della curva
%    OIS del punto 8 (ACT/365, capitalizzazione continua), q = 0.11%.
%  - sigmaStorica = deviazione standard annualizzata (sqrt(252)) dei log-rendimenti giornalieri
%    degli ultimi due anni, calcolata sul campione fino a t0.
%  - Griglia giornaliera: 252 giorni lavorativi/anno, 126 passi per semestre. Le date
%    cedolari reali sono t0 + 6, 12, ..., 48 mesi (solo per sconti e survival).
%  - Sconto: curva EUR OIS (interpolazione lineare degli zero rate) alle date cedolari.
%  - Credito: survival probability Q del punto 9, indipendente dall'indice azionario.
%  - Default: recovery 40% del nozionale, pagata alla fine del periodo in cui avviene il
%    default (scontata a quella data); nessun rateo di cedola in caso di default.
%  - Rimborso anticipato alla prima data cedolare con S/S0 > 1.15; cedola pagata se
%    S/S0 > 0.95 (anche alla data di rimborso). Seed: rng(42).

% Riutilizziamo la serie storica per la volatilità annualizzata.
% Il valore iniziale è lo spot dell'assignment, non il prezzo di chiusura.
px_series = livelliS; % L'ultima data del campione coincide con t0.
rendimentiStorici = diff(log(px_series));
sigmaStorica = std(rendimentiStorici)*sqrt(252);
% Zero rate OIS 1M e dividend yield già definiti all'inizio.
r_rf = rOIS1M;
q_div = qDividendi;
fprintf('Volatilità storica annualizzata: %.4f%%\n',100*sigmaStorica);
fprintf('Zero rate OIS 1M: %.6f%%\n',100*r_rf);
% --- PARAMETRI DEL BOND ---
% Fissiamo numero di simulazioni, durata, nozionale e condizioni cedolari.
N_sim   = 20000;
N_steps = 4*252;            % 1008 passi giornalieri
dt      = 4 / N_steps;      % = 1/252
Nozionale = 100;
C_annual  = 0.04;
delta_i   = 0.5;
Cedola_sem = Nozionale * C_annual * delta_i;   % 2 EUR
R_rec = 0.40;
call_barrier   = 1.15 * S0;
coupon_barrier = 0.95 * S0;
step_per_sem   = 126;

% --- SCONTI OIS E SURVIVAL PROBABILITY ALLE 8 DATE CEDOLARI ---
coupon_dates = (t0 + calmonths(6*(1:8)))';
D_ois_sem    = get_OIS_discount(coupon_dates, discCurve, t0)';                      % 1x8
S_tilde_sem  = calc_S_tilde(coupon_dates, known_dates, known_lambdas, t0)';         % 1x8

% --- SIMULAZIONE MONTE CARLO (GBM SOTTO Q), MEMORIZZANDO SOLO LE DATE CEDOLARI ---
rng(42);
drift     = (r_rf - q_div - 0.5*sigmaStorica^2) * dt;
diffusion = sigmaStorica * sqrt(dt);
logS  = log(S0) * ones(N_sim,1);
S_sem = zeros(N_sim, 8);
% A ogni giorno aggiorniamo il log-prezzo per tutte le traiettorie.
% Memorizziamo soltanto i prezzi alle date semestrali, utili per i flussi.
for step = 1:N_steps
    logS = logS + drift + diffusion * randn(N_sim,1);
    if mod(step, step_per_sem) == 0
        S_sem(:, step/step_per_sem) = exp(logS);
    end
end

% --- VALUTAZIONE (CON CREDITO E, PER CONFRONTO, SENZA CREDITO) ---
[path_PVs, early_calls] = valuta_bond(S_sem, D_ois_sem, S_tilde_sem, call_barrier, ...
    coupon_barrier, Cedola_sem, Nozionale, R_rec);
prezzo_bond = mean(path_PVs);
std_err     = std(path_PVs) / sqrt(N_sim);

pv_nocredit = valuta_bond(S_sem, D_ois_sem, ones(1,8), call_barrier, ...
    coupon_barrier, Cedola_sem, Nozionale, R_rec);
prezzo_nocredit = mean(pv_nocredit);

n_early = sum(early_calls(1:7));        % rimborsi PRIMA della scadenza
n_mat   = early_calls(8);               % S>1.15*S0 alla scadenza: coincide con il payoff finale
fprintf(' PREZZO STIMATO BOND UNICREDIT: %.4f EUR\n', prezzo_bond);
fprintf(' Errore standard MC           : %.4f\n', std_err);
fprintf(' Intervallo di confidenza 95%%: [%.4f, %.4f] EUR\n', ...
    prezzo_bond - 1.96*std_err, prezzo_bond + 1.96*std_err);
fprintf(' Prezzo senza rischio credito : %.4f EUR (effetto credito: %.4f)\n', ...
    prezzo_nocredit, prezzo_bond - prezzo_nocredit);
fprintf('Rimborsi anticipati (semestri 1-7): %d / %d (%.2f%%)\n', n_early, N_sim, 100*n_early/N_sim);
fprintf('S > 1.15*S0 alla scadenza (non anticipato): %d (%.2f%%)\n', n_mat, 100*n_mat/N_sim);
disp(table((1:8)', coupon_dates, D_ois_sem', S_tilde_sem', early_calls', ...
    'VariableNames', {'Semestre','Data','Sconto_OIS','Survival_Q','Rimborsi'}));


%% ========================================================================
%% (xi) PAYOFF DIPENDENTE DA DUE INDICI E COMPONENTI ESOTICHE
%% ========================================================================
% Parametri per il secondo indice e per il payoff del derivato esotico: 
% un'opzione path-dependent a scadenza T che combina una componente 
% partial lookback call a strike variabile con una componente barriera 
% down-and-out su un secondo sottostante Pt.
rng(42,'twister');
P0 = 32900;
sigma_P = 0.075;
q_P = 0;
rho = 0.8;
K2 = 32400;
M = 10000;
% Riutilizziamo spot e dividend yield comuni e volatilità storica del punto (x).
sigma_S = sigmaStorica;
q_S = qDividendi;
T = T_opzioni;
dt = 1/252;

% Usiamo la curva OIS in memoria, senza rileggere un file di output.
% Interpoliamo il logaritmo degli sconti con PCHIP, come nel codice originale.
% PCHIP è un'interpolazione cubica a tratti che preserva la forma dei dati.
t_nodes = days(discCurve.knots-t0)/365;
lnDF_nodes = log(discCurve.discounts);
% Costruiamo passi di 1/252 anni e un ultimo passo più corto, per arrivare
% esattamente alla scadenza ACT/365 delle opzioni (24 giorni di calendario).
t_grid = (0:dt:T)';
% Aggiungiamo la scadenza: con T = 24/365 non è un multiplo di dt.
t_grid = [t_grid; T];
passiTempo = diff(t_grid);
N_steps = length(passiTempo);
T_eff = t_grid(end);
lnDF_grid = interp1(t_nodes,lnDF_nodes,t_grid,'pchip');
DF_grid = exp(lnDF_grid);
D_0_T = DF_grid(end);
% Tasso forward medio in ogni intervallo: coerente con lo sconto OIS finale.
r_forward = -diff(lnDF_grid)./passiTempo;

% Cholesky: L'*L = matrice di correlazione. Moltiplichiamo ogni coppia
% di shock indipendenti per L per generare la correlazione assegnata.
CorrMatrix = [1 rho; rho 1];
L = chol(CorrMatrix);
S = zeros(M,N_steps+1);
P = zeros(M,N_steps+1);
S(:,1) = S0;
P(:,1) = P0;

% Simuliamo con la soluzione esatta del GBM, un intervallo alla volta.
for j = 1:N_steps
    shockIndipendenti = randn(M,2);
    shockCorrelati = shockIndipendenti*L;
    passo = passiTempo(j);
    drift_S = (r_forward(j)-q_S-sigma_S^2/2)*passo;
    drift_P = (r_forward(j)-q_P-sigma_P^2/2)*passo;
    S(:,j+1) = S(:,j).*exp(drift_S+sigma_S*sqrt(passo)*shockCorrelati(:,1));
    P(:,j+1) = P(:,j).*exp(drift_P+sigma_P*sqrt(passo)*shockCorrelati(:,2));
end
% --- CALCOLO DEL PAYOFF DEL DERIVATO ESOTICO ---
% Formula del derivato:
% Pi_T^(4) = max(S_T - max_{t in [t0, t0+15gg]} S_t, 0) * 1_{min_{t in [t0,T]} P_t > K2}

% --- PARTE A: MASSIMO DI S_T NEI PRIMI 15 GIORNI ---
% Nota: sulla griglia giornaliera (dt = 1/252), 15 giorni lavorativi
% corrispondono all'indice di colonna 1 + 15 = 16 (da t0 a t_{15}).
% Interpretiamo i 15 giorni come lavorativi, come nel codice originale.
steps_15gg = 15;
idx_end_15gg = min(1 + steps_15gg, size(S, 2));

% Calcolo del massimo per ciascuna traiettoria nella finestra [t0, t0+15gg]
S_max_15gg = max(S(:, 1:idx_end_15gg), [], 2);

% Valore finale dell'indice EURO STOXX 50 alla maturity T
S_T = S(:, end);

% Componente opzionale (Lookback call a finestra parziale con strike flottante)
lookback_part = max(S_T - S_max_15gg, 0);

% --- PARTE B: CONDIZIONE DI BARRIERA DOWN-AND-OUT SU P_T ---
% Monitoraggio su tutta la griglia simulata da t0 a T (incluso t0)
P_min_T = min(P, [], 2);

% Funzione indicatrice: 1 se P_t rimane strettamente sopra K2 per tutto [t0, T]
is_alive = double(P_min_T > K2);

% --- PAYOFF FINALE A SCADENZA T PER CIASCUNA DELLE M TRAIETTORIE ---
payoff_T = lookback_part .* is_alive;

% --- PREZZATURA E DIAGNOSTICA MONTE CARLO ---
% Prezzo dell'opzione al tempo t0: V0 = D(0,T) * mean(Payoff_T)
discounted_payoffs = D_0_T * payoff_T;
V0 = mean(discounted_payoffs);

% Errore standard Monte Carlo e intervallo di confidenza al 95%
MC_std_err = std(discounted_payoffs) / sqrt(M);
CI_95 = [V0 - 1.96 * MC_std_err, V0 + 1.96 * MC_std_err];

% Percentuale di traiettorie che NON toccano la barriera K2
perc_alive = mean(is_alive) * 100;

% --- STAMPA DEI RISULTATI ---
fprintf('============================================================\n');
fprintf(' RISULTATI PRICING OPZIONE ESOTICA \n');
fprintf('============================================================\n');
fprintf(' Traiettorie simulate (M)         : %d\n', M);
fprintf(' Scadenza T (anni)                : %.4f (%d passi)\n', T_eff, N_steps);
fprintf(' Fattore di sconto D(0,T)         : %.6f\n', D_0_T);
fprintf(' Tasso zero equivalente r(0,T)    : %.4f%%\n', -log(D_0_T)/T_eff * 100);
fprintf(' Traiettorie sopravvissute (>K2)  : %.2f%%\n', perc_alive);
fprintf('------------------------------------------------------------\n');
fprintf(' Prezzo opzione V0                : %.4f\n', V0);
fprintf(' Errore Standard Monte Carlo      : %.4f\n', MC_std_err);
fprintf(' Intervallo di Confidenza 95%%     : [%.4f, %.4f]\n', CI_95(1), CI_95(2));
fprintf('============================================================\n');

% --- GRAFICI DELLA SIMULAZIONE MONTE CARLO ---
% Selezioniamo un sottoinsieme di traiettorie per rendere leggibili i grafici
n_plot = min(100, M);

figure('Name', 'Simulazione Monte Carlo - Opzione Esotica Multi-Indice', ...
       'Color', 'w', 'Position', [100, 100, 1200, 750]);

% --- TRAIETTORIE EURO STOXX 50 (S_T) ---
subplot(2, 2, 1);
plot(t_grid, S(1:n_plot, :)', 'LineWidth', 0.8);
hold on;
% Linea verticale che delimita la finestra iniziale dei primi 15 giorni
t_15gg = t_grid(idx_end_15gg);
xline(t_15gg, '--k', 'LineWidth', 1.4);
text(t_15gg, max(S(1:n_plot, :), [], 'all'), ' Fine finestra 15gg', ...
     'VerticalAlignment', 'top', 'FontWeight', 'bold', 'FontSize', 9);
title('Traiettorie Simulate EURO STOXX 50 (S_t)');
xlabel('Tempo t (anni)');
ylabel('Livello Indice S_t');
grid on;
hold off;

% --- TRAIETTORIE INDICE P_T E BARRIERA DOWN-AND-OUT K2 ---
subplot(2, 2, 2);
hold on;
alive_sub = is_alive(1:n_plot) == 1;
% Traiettorie eliminate (toccano o scendono sotto K2) in rosso tenue
if any(~alive_sub)
    p_dead = plot(t_grid, P(~alive_sub, :)', 'Color', [0.85, 0.25, 0.25], 'LineWidth', 0.8);
end
% Traiettorie sopravvissute (> K2) in verde tenue
if any(alive_sub)
    p_alive = plot(t_grid, P(alive_sub, :)', 'Color', [0.15, 0.65, 0.35], 'LineWidth', 0.8);
end
% Linea orizzontale della barriera K2
p_bar = yline(K2, '--k', sprintf('Barriera K_2 = %d', K2), ...
              'LineWidth', 1.6, 'LabelHorizontalAlignment', 'left');
title(sprintf('Traiettorie Indice P_t (Sopravvissute: %.1f%%)', perc_alive));
xlabel('Tempo t (anni)');
ylabel('Livello Indice P_t');
grid on;
hold off;

% --- CONVERGENZA DELLA STIMA MONTE CARLO V0 ---
subplot(2, 2, [3, 4]);
sim_idx = (1:M)';
cum_mean = cumsum(discounted_payoffs) ./ sim_idx;
% Calcolo della deviazione standard cumulativa per le bande di confidenza al 95%
cum_sq   = cumsum(discounted_payoffs.^2) ./ sim_idx;
cum_var  = max(cum_sq - cum_mean.^2, 0);
cum_se   = sqrt(cum_var ./ sim_idx);

% Campionamento ogni 10 passi per velocizzare il rendering grafico
step_p = max(1, floor(M / 1000));
idx_p  = 10:step_p:M;

fill([idx_p, fliplr(idx_p)], ...
     [(cum_mean(idx_p) - 1.96 * cum_se(idx_p))', ...
     fliplr((cum_mean(idx_p) + 1.96 * cum_se(idx_p))')], ...
     [0.2, 0.5, 0.85], 'FaceAlpha', 0.2, 'EdgeColor', 'none', ...
     'DisplayName', 'Intervallo di Confidenza 95%');
hold on;
plot(idx_p, cum_mean(idx_p), 'Color', [0.1, 0.35, 0.75], ...
    'LineWidth', 1.6, 'DisplayName', 'Stima Cumulativa V_0');
yline(V0, '--r', sprintf('V_0 Finale = %.4f', V0), 'LineWidth', ...
    1.3, 'DisplayName', 'Prezzo Finale V_0');
title(['Convergenza del Prezzo Monte Carlo V_0 al ' ...
    'Crescere delle Simulazioni']);
xlabel('Numero di Traiettorie Simulate (M)');
ylabel('Prezzo Opzione V_0');
legend('Location', 'best');
grid on;
hold off;

%% ========================================================================
%% FUNZIONI LOCALI
%% ========================================================================
% Le funzioni ausiliarie sono tutte in fondo al file, per poter eseguire
% lo script anche nelle versioni MATLAB che richiedono questa struttura.

function [date,prezzi] = leggiSerie(file,foglio,intervallo)
    % I file forniti hanno date Excel e prezzi numerici nella terza colonna.
    dati = readcell(file,'Sheet',foglio,'Range',intervallo);
    numeroRighe = size(dati,1);
    date = NaT(numeroRighe,1);
    prezzi = zeros(numeroRighe,1);
    % Estraiamo la data e il prezzo di chiusura da ciascuna riga.
    for i = 1:numeroRighe
        date(i) = dati{i,1};
        prezzi(i) = dati{i,3};
    end
    % Riordiniamo anche i prezzi secondo l'ordine cronologico delle date.
    [date,ordine] = sort(date);
    prezzi = prezzi(ordine);
end

function C = prezzoBS(S,K,T,r,q,sigma)
    % Normale standard via erfc: non richiede normcdf.
    N = @(x) 0.5*erfc(-x/sqrt(2));
    d1 = (log(S/K)+(r-q+sigma^2/2)*T)/(sigma*sqrt(T));
    d2 = d1-sigma*sqrt(T);
    C = S*exp(-q*T)*N(d1)-K*exp(-r*T)*N(d2);
end
function out = statisticheMC(y,z95)
    % Ogni elemento di y rappresenta un'osservazione indipendente
    % (nel caso antitetico: media di una coppia).
    % Prezzo medio e semiampiezza dell’intervallo di confidenza.
    m = mean(y);
    h = z95*std(y,0)/sqrt(numel(y));
    out = [m,m-h,m+h,2*h];
end
function graficoDensita(giorni,m,s,titolo)
    x=linspace(min(m-4.5*s),max(m+4.5*s),800);
    figure('Name',titolo,'Color','w'); hold on;
    stili={'-','--',':'};
    for j=1:numel(giorni)
        f=exp(-0.5*((x-m(j))/s(j)).^2)/(sqrt(2*pi)*s(j));
        plot(x,f,stili{j},'LineWidth',2,'DisplayName',sprintf('%d gg',giorni(j)));
    end
    xlabel('Livello futuro del VSTOXX (punti di volatilita'')'); ylabel('Densità');
    title(titolo); legend('Location','best'); grid on; hold off;
end
function y = densita_VG(x, m0, m, sigma, a)
    % Per x diverso da m0 si usa la stessa formula con Bessel K.
    % besselk(...,1) restituisce exp(Z)*K(Z). Il successivo -Z
    % elimina quel fattore in log, riducendo problemi numerici nelle code.
    differenza = x - m0;
    dist = abs(differenza);
    D = sqrt(2*sigma^2 + m^2);
    nu = a - 0.5;
    y = zeros(size(x));

    fuoriDalCentro = dist > 0;
    Z = D*dist(fuoriDalCentro)/sigma^2;
    logDensita = 0.5*log(2) + differenza(fuoriDalCentro)*m/sigma^2 ...
        + nu*log(dist(fuoriDalCentro)/D) ...
        + log(besselk(abs(nu), Z, 1)) - Z ...
        - gammaln(a) - log(sigma) - 0.5*log(pi);
    y(fuoriDalCentro) = exp(logDensita);

    % In m0, la formula originale produce un prodotto indeterminato.
    % Il limite per a > 1/2 segue integrando la Normale condizionata
    % rispetto alla Gamma. Per a <= 1/2 il limite è infinito.
    if nu > 0
        y(~fuoriDalCentro) = exp(gammaln(nu) - gammaln(a) ...
            - log(sigma) - 0.5*log(2*pi) ...
            - nu*log1p(m^2/(2*sigma^2)));
    else
        y(~fuoriDalCentro) = Inf;
    end
end
function S = calc_S_tilde(target_dates, known_dates, known_lambdas, t0)
% Survival probability risk-neutral S~(t) = Q(tau > t) (vettoriale).
% Hazard rate costante a tratti: lambda_k vale tra known_dates(k) e known_dates(k+1),
% con known_dates(1) = t0. Tempo in ACT/365.
% L'hazard cumulato H(t) è lineare a tratti, quindi S = exp(-H) è esatta;
% oltre l'ultimo nodo si estrapola con l'ultimo hazard.
tk  = [0; days(known_dates(2:end) - t0) / 365];
lam = known_lambdas(:);
H   = [0; cumsum(lam .* diff(tk))];
T   = max(days(target_dates - t0) / 365, 0);
S   = exp(-interp1(tk, H, T, 'linear', 'extrap'));
end

function D = get_OIS_discount(target_dates, discCurve, t0)
% Fattore di sconto OIS D(t0,T) alle date target (vettoriale).
% Interpolazione lineare degli zero rate (ACT/365, capitalizzazione continua)
% sui nodi di discCurve (escluso il nodo t0, dove lo zero rate è NaN).
T = days(target_dates - t0) / 365;
knots_yrs = days(discCurve.knots(2:end) - t0) / 365;
z_rates   = discCurve.rates(2:end);
z_interp  = interp1(knots_yrs, z_rates, T, 'linear', 'extrap');
D = exp(-z_interp .* T);
D(T <= 0) = 1;
end
function npv = calc_cds_npv(lam_cand, s_k, pay_dates, known_dates, known_lambdas, t0, R, discCurve)
% Differenza premio meno protezione (lato venditore protezione) di un CDS con spread s_k, per un nuovo hazard lam_cand
% sull'ultimo tratto. npv = s*(A+B) - C con:
%   A = sum S_i D_i tau_i                    (premium leg)
%   B = sum (S_{i-1}-S_i) D_mid tau_i/2      (accrued premium, midpoint)
%   C = (1-R) sum (S_{i-1}-S_i) D_mid        (default leg, midpoint)
    pay_dates  = pay_dates(:);
    curr_dates = [known_dates(:); pay_dates(end)];
    curr_lams  = [known_lambdas(:); lam_cand];

    prev_dates = [t0; pay_dates(1:end-1)];
    tau   = days(pay_dates - prev_dates) / 360;                     % ACT/360
    S_all = calc_S_tilde([t0; pay_dates], curr_dates, curr_lams, t0);
    S_i   = S_all(2:end);
    dF    = S_all(1:end-1) - S_i;                                   % prob. di default nel periodo
    D_i   = get_OIS_discount(pay_dates, discCurve, t0);
    D_mid = get_OIS_discount(prev_dates + (pay_dates - prev_dates)/2, discCurve, t0);

    A = sum(S_i .* D_i .* tau);
    B = sum(dF .* D_mid .* tau / 2);
    C = (1 - R) * sum(dF .* D_mid);
    npv = s_k * (A + B) - C;
end
function [pv, early_calls] = valuta_bond(S_sem, D, S_surv, call_barrier, coupon_barrier, ...
        cedola, N, R_rec)
% PV per traiettoria (vettoriale). S_sem: N_sim x 8 (spot alle date cedolari).
% D, S_surv: 1x8 (sconto OIS e survival Q alle date cedolari).
    n = size(S_sem,1);
    pv = zeros(n,1);
    alive = true(n,1);                         % non ancora rimborsato
    early_calls = zeros(1,8);
    % Recovery cumulata fino al semestre i: sum_j (S_{j-1}-S_j) D_j R N
    cum_rec = cumsum(-diff([1, S_surv]) .* D) * R_rec * N;

    for i = 1:8
        cond_call = alive & (S_sem(:,i) > call_barrier);
        cond_cpn  = alive & (S_sem(:,i) > coupon_barrier);   % include chi viene rimborsato
        pv(cond_cpn)  = pv(cond_cpn)  + cedola * D(i) * S_surv(i);
        pv(cond_call) = pv(cond_call) + N * D(i) * S_surv(i) + cum_rec(i);
        early_calls(i) = sum(cond_call);
        alive = alive & ~cond_call;
    end
    % Traiettorie mai rimborsate: nozionale a scadenza + recovery fino a 4 anni
    pv(alive) = pv(alive) + N * D(8) * S_surv(8) + cum_rec(8);
end


%% ========================================================================