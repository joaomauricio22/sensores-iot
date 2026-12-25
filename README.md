# Sentinela — Telemetria Veicular (OBD-II) e Detecção de Eventos de Risco

Sistema para **receber, padronizar, armazenar e analisar dados de telemetria veicular**
coletados via interface **OBD-II**, identificando e **classificando** eventos de condução
de risco (frenagens bruscas, acelerações intensas, curvas em alta velocidade, excesso de
velocidade, RPM excessivo e acelerador brusco), com **score de segurança** do condutor,
**mapa do trajeto** e **relatórios visuais**.

- **Tecnologias:** Python, Flask (Flask-RESTful), SQLAlchemy, PostgreSQL, scikit-learn,
  matplotlib, CustomTkinter, tkintermapview, OpenStreetMap, Docker

## Estrutura do projeto

```
Trabalho_PAV/
├── README.md               # Este documento
├── iniciar_sentinela.cmd   # Inicia tudo (Docker + API + interface)
├── iniciar_sentinela.vbs   # Roda o .cmd em segundo plano (sem janela de terminal)
├── criar_atalho.ps1        # Cria o atalho "Sentinela" na Área de Trabalho
├── projeto_api/            # Modelos, API, análise e Docker
│   ├── entities/           # Classes de modelo (SQLAlchemy)
│   ├── repositories/       # Operações no banco de dados
│   ├── services/           # Regras de negócio + importação + análise
│   │   ├── detectors/      # Detectores de risco (herança/polimorfismo)
│   │   ├── features.py     # Extração de atributos (Força G, aceleração, instabilidade)
│   │   ├── ImportadorService.py   # Importação, padronização e limpeza dos CSVs
│   │   ├── LimiaresService.py     # Leitura/validação de config/limiares.json
│   │   └── limpeza.py             # Regras de limpeza dos dados brutos
│   ├── controllers/        # Recebimento das requisições HTTP
│   ├── routes/             # Mapeamento de URLs
│   ├── config/             # limiares.json (fonte única dos limites e sensores)
│   ├── app.py              # Ponto de entrada da API
│   ├── settings.py         # Configuração da conexão com o banco
│   ├── init.sql            # Script de criação do banco
│   ├── seed.py             # Importa os CSVs (opcional; o banco começa vazio)
│   ├── reanalisar.py       # Reanalisa as rotas com os limiares atuais
│   ├── avaliar_ml.py       # Métricas do detector de ML (precisão/recall/F1/silhouette)
│   ├── test_api.py         # Testes dos endpoints e regras
│   ├── test_limpeza.py     # Testes unitários da limpeza
│   ├── dados/              # Arquivos CSV de telemetria (não versionados)
│   ├── Dockerfile
│   ├── docker-compose.yml
│   └── requirements.txt
│
├── projeto_interface/      # Interface gráfica (separada da API)
│   ├── main.py             # Janela principal com navegação lateral (CustomTkinter)
│   ├── tabs.py             # Seções: Dados, Visão Geral, Gráfico, Sensores, Mapa, Comparar
│   ├── api_client.py       # Cliente HTTP
│   ├── relatorio.py        # Gerador do relatório visual (HTML autocontido, com mapa)
│   ├── gerar_relatorio.py  # Relatório via linha de comando → apresentacao/relatorios/
│   ├── dados_sinteticos.py # Gerador de CSVs sintéticos (perfis de demonstração)
│   ├── gerar_dados_teste.py# Grava os CSVs demo → apresentacao/dados_teste/
│   ├── assets/             # Logo e ícone do Sentinela (PNG/ICO)
│   └── capturar_telas.py   # Captura as telas (exige API no ar) → apresentacao/imgs/
│
└── apresentacao/           # Material de apoio (slides e relatórios de exemplo)
    ├── dados_teste/        # CSVs sintéticos prontos para importar
    ├── relatorios/         # Relatórios visuais (HTML) gerados
    └── imgs/               # Capturas de tela e foto do adaptador
```

## Modelo de dados (3 tabelas)

```
rota 1 ── N leitura 1 ── N evento_risco
```

| Tabela | Descrição |
|---|---|
| `rota` | Uma viagem monitorada (nome + arquivo de origem + data de importação) |
| `leitura` | Frame de telemetria: valores dos sensores em um instante (velocidade, RPM, aceleração X/Y/Z, acelerador, GPS) |
| `evento_risco` | Evento de risco detectado (canal/sensor, valor, Força G, instabilidade, classificação, método, instante) |

- **Integridade:** chaves estrangeiras com `ON DELETE CASCADE` (excluir uma rota remove
  leituras e eventos; excluir uma leitura remove seus eventos).
- **Restrições únicas:** `leitura (rota_id, data_hora)` evita frames duplicados;
  `evento_risco (leitura_id, metodo, classificacao, canal)` evita eventos repetidos.
- Os **limiares de detecção** e o **catálogo de sensores** ficam em `config/limiares.json`
  (fonte única, versionada), não em uma tabela.

## Regras de negócio (10)

> Neste domínio, cada **sensor** corresponde a um canal de medição do veículo
> (velocidade, RPM, aceleração X/Y/Z, ...), e cada **leitura** é um frame de telemetria
> com os valores desses sensores em um mesmo instante.

As 10 regras (texto original, conforme enviadas na Parte 1):

1. **Identificação do sensor:** cada sensor deve possuir um identificador único no sistema.
2. **Dados obrigatórios da leitura:** uma leitura só poderá ser registrada se possuir
   sensor, valor medido e data/hora da coleta.
3. **Sensor cadastrado:** o sistema não deve permitir o registro de uma leitura associada
   a um sensor que não esteja cadastrado.
4. **Valores válidos:** o sistema não deve armazenar leituras com valores que não sejam
   numéricos ou incompatíveis com o tipo de dado produzido pelo sensor.
5. **Leituras duplicadas:** o sistema não deve considerar como nova leitura duas medições
   do mesmo sensor com o mesmo valor e o mesmo instante de coleta.
6. **Limites de operação:** cada sensor deve possuir limites mínimo e máximo de referência
   para suas medições, de acordo com seu tipo.
7. **Identificação de anomalias:** uma leitura que ultrapasse os limites de referência ou
   apresente comportamento significativamente diferente do padrão histórico deve ser
   identificada como potencialmente anômala.
8. **Classificação pelo modelo:** as leituras submetidas ao modelo de Machine Learning
   devem receber uma classificação indicando comportamento normal ou potencialmente anômalo.
9. **Registro das anomalias:** toda anomalia identificada deve manter informações sobre o
   sensor, valor, data/hora e método utilizado para sua identificação.
10. **Análise histórica:** o sistema deve utilizar dados históricos dos sensores para
    calcular padrões estatísticos e fornecer informações utilizadas na identificação de
    comportamentos anormais.

### Onde cada regra está implementada

| Regra | Implementação |
|---|---|
| 1 | `config/limiares.json` → `sensores.*.id` (`S01`...`S08`) |
| 2 | `LeituraService.add` (exige rota + data/hora + ao menos um valor medido, sendo os valores os sensores/canais) |
| 3 | `LimiaresService.get_sensores` + `EventoRiscoService.__validar_canal` (validação por nome) |
| 4 | `fields.Float` (Marshmallow) + `LeituraService.__validar_numero` |
| 5 | `UniqueConstraint(rota_id, data_hora)` + deduplicação no importador |
| 6 | `config/limiares.json` → `sensores.*.min/max` e `limiares.*` |
| 7 | `LimiteDetector` + `EstatisticoDetector` + `ModeloMLDetector` |
| 8 | `ModeloMLDetector` (DBSCAN + RandomForest) — classifica normal × anômalo; só as anômalas são persistidas |
| 9 | `EventoRisco` (canal, valor, data/hora, método) |
| 10 | `ModeloMLDetector` (histórico das outras rotas) + `EstatisticoDetector` (z-score) |

> **Notas de interpretação:**
> - **Regra 3:** a leitura é um frame com colunas fixas, e cada coluna corresponde a um
>   sensor do catálogo — um canal não cadastrado não possui coluna e, portanto, não pode
>   ser persistido na leitura. A validação **por nome** acontece nos eventos
>   (`EventoRiscoService.__validar_canal`), que referenciam canais livremente.
> - **Regra 8:** o modelo classifica **todas** as leituras como normal ou anômala
>   internamente; por eficiência e pela regra 9, apenas as anômalas são persistidas.
> - **Regra 6:** os limites `min`/`max` são de **referência** (não rejeitam leituras);
>   a detecção de risco usa os limiares da seção `limiares`.

## Detecção de risco (3 métodos, 6 classificações)

**Métodos de detecção** (herança/polimorfismo em `services/detectors/`):

- **LIMITE** — compara cada leitura com os limiares de referência (do JSON).
- **ESTATISTICO** — z-score da Força G em relação ao histórico da rota (`|z| > zscore_max`).
- **MODELO_ML** — DBSCAN (pseudo-rótulos) + RandomForest, treinado com as outras rotas
  (fallback para a própria rota quando o histórico é pequeno).

**Classificações** (atribuídas conforme a física do veículo):

| Classificação | Critério (limiar padrão) |
|---|---|
| Frenagem brusca | aceleração longitudinal < -3,0 m/s² |
| Aceleração brusca | aceleração longitudinal > +2,5 m/s² |
| Curva em alta velocidade | aceleração lateral > 3,0 m/s² e velocidade > 30 km/h |
| Excesso de velocidade | velocidade > 100 km/h |
| RPM excessivo | RPM > 5000 |
| Acelerador brusco | variação do acelerador > 15 %/s |
| Comportamento atípico | z-score / modelo de ML |

A Força G resultante é `√(ax² + ay²)`; a instabilidade é o desvio padrão da aceleração
numa janela de ~3 s. O limiar da Força G resultante é `forca_g_max` (padrão 3,0 m/s²;
quando ausente no JSON, usa `lateral_max`).

O **score de segurança** (0–100) começa em 100 e desconta pontos conforme a severidade
de cada tipo de evento (`PESOS_SCORE`). A penalidade é **normalizada pela distância
percorrida** (densidade de risco por km): isso evita que rotas longas acumulem pontos
apenas por serem longas (e saturem em 0) e torna rotas de tamanhos diferentes
comparáveis. Quando a rota não tem GPS, a duração é usada como aproximação de
exposição. A mesma leitura sinalizada por dois métodos distintos (ex.: z-score e ML
como "Comportamento atípico") é contada **uma única vez** no resumo/score — os dois
registros permanecem na tabela `evento_risco` (Regra 9).

### Análise idempotente e reanálise

Cada rota guarda o instante da última análise (`rota.data_analise`). A análise é
executada automaticamente quando a rota é criada (importação) e **reagendada** sempre que
uma leitura é criada, editada ou excluída (o campo é invalidado por
`LeituraService.__invalidar_analise`). Como o modelo de ML treina com as leituras das
**outras** rotas (histórico), importar ou excluir uma rota também invalida a análise de
todas as demais (`RotaRepository.invalidar_analises`), para que os eventos não fiquem
obsoletos em relação ao histórico.

- **Análise automática** (`resumo`/`gráfico`): acrescenta apenas os eventos novos,
  preservando os já existentes — inclusive os cadastrados manualmente via CRUD
  (método `MANUAL`). Quando uma leitura é editada, os eventos gerados pelos
  detectores sobre aquela leitura são removidos (ficam obsoletos) e a rota é
  reanalisada.
- **Reanálise forçada** (`POST /rotas/<id>/analisar`, botão "Reanalisar" ou
  `python reanalisar.py`): regenera os eventos dos detectores do zero, **preservando
  os eventos manuais** — útil após editar `config/limiares.json` ou corrigir uma leitura.
- **Concorrência:** a análise usa um bloqueio por rota (`SELECT ... FOR UPDATE`),
  então requisições simultâneas de resumo/gráfico não duplicam eventos.

### Limpeza na importação

Antes de persistir, o importador:
- limita a aceleração de cada eixo a ±5 m/s² (spikes fisicamente improváveis);
- descarta leituras com velocidade acima de 200 km/h;
- mantém no máximo 3 leituras consecutivas com o veículo parado;
- descarta linhas com valores não numéricos (`NaN`/`Infinity`), contabilizadas
  no relatório (`valores_invalidos`).

A rota **não é dividida** por intervalos de tempo: é a viagem inteira.

## Como executar

### Atalho (recomendado)

Rode uma vez, na raiz do projeto:

```bash
powershell -ExecutionPolicy Bypass -File criar_atalho.ps1
```

Isso cria o atalho **"Sentinela"** na Área de Trabalho. A partir daí, **dois cliques**
bastam, **sem abrir janela de terminal**: o `iniciar_sentinela.vbs` executa o
`iniciar_sentinela.cmd` em segundo plano, que abre o Docker Desktop (se preciso),
sobe banco + API, aguarda a API responder e abre a interface. Se algo falhar, uma
caixa de mensagem aponta o log em `logs/iniciar_sentinela.log`.

> Para não precisar abrir o Docker manualmente, ative em **Docker Desktop →
> Settings → General → "Start Docker Desktop when you sign in"**. Os containers têm
> `restart: unless-stopped`, então sobem sozinhos junto com o Docker.
> Para **parar** sem perder os dados, use `docker compose stop` (não `down`).

### Passo a passo manual

> No Windows, abra o **Docker Desktop** antes e rode os comandos no **CMD** (ou PowerShell).

```bash
cd projeto_api
docker compose up --build -d    # sobe API (8080) + banco (5432)
```

A API fica em `http://localhost:8080/telemetria`. O banco **inicia vazio**: a primeira
rota cadastrada recebe o **id 1**.

Interface gráfica (roda fora do container; instale as dependências uma vez):

```bash
cd projeto_interface
pip install requests matplotlib pillow customtkinter tkintermapview
python main.py
```

### Configuração da API

Por padrão a interface fala com `http://localhost:8080/telemetria`. Para apontar para
outra máquina (ex.: um servidor na rede, para um futuro app no celular), defina a
variável de ambiente antes de abrir a interface:

```bash
set SENTINELA_API_URL=http://192.168.0.10:8080/telemetria
python main.py
```

Na interface: **Dados → Rotas → Nova Rota** (importa um ou mais CSVs) → o sistema
**analisa automaticamente** e exibe **Visão Geral (score)**, **Gráfico**,
**Análise por Sensor**, **Mapa** (trajeto + eventos), permite **comparar rotas** e fazer
o **CRUD completo** de rotas, leituras e eventos.

Comportamentos da interface:

- **Nova Rota** aceita **vários CSVs de uma vez**; cada arquivo vira uma rota
  com o nome do próprio arquivo.
- Ao **editar uma rota**, deixar o campo **"Arquivo de origem"** em branco
  **preserva** o nome anterior (a edição não apaga o arquivo de origem por acidente).
- As tabelas de **Dados** carregam na primeira visita a cada aba e, depois disso,
  são atualizadas **manualmente** pelo botão **Atualizar** (criar/editar/excluir
  não recarrega a tabela; só o combo global de rotas).
- O seletor **"Rota em análise"** (barra superior) aparece em
  **Visão Geral**, **Gráfico**, **Sensores** e **Mapa**.
- **Gráfico** e **Sensores** têm barra de **zoom/pan** (matplotlib).
- **Mapa** mostra o **trajeto** da rota e os **eventos de risco** sobre o
  OpenStreetMap, com zoom e arraste; exige internet para carregar os tiles.
- Em **Sensores**, a caixa **"Todas as rotas"** agrega as leituras de todas as
  rotas na tabela e no gráfico de barras (cada leitura conta uma vez, então
  rotas longas pesam mais). Desmarcada, analisa apenas a rota selecionada.
- No **Gráfico**, o seletor **"Painel"** (barra superior) permite exibir um único
  canal (Velocidade, Força G ou RPM) em tela cheia ou os três empilhados (**Todos**).
- Na **Visão Geral**, o botão **"Relatório visual (HTML)"** abre uma janela para
  **nomear** o relatório e escolher a pasta (padrão: `apresentacao/relatorios`), e
  gera um arquivo autocontido (logo + cards + gráficos + **mapa do trajeto** + tabelas)
  que abre no navegador e imprime em PDF — inclusive **sem internet**.
- Se a API estiver fora do ar, a interface mostra **"API offline"** com o botão
  **"Tentar novamente"** e tenta reconectar sozinha.

## Endpoints principais

| Método | Rota | Descrição |
|---|---|---|
| GET / POST | `/telemetria/rotas` | Listar / cadastrar rotas |
| POST | `/telemetria/rotas/importar` | Importar CSV como rota |
| GET / PUT / DELETE | `/telemetria/rotas/<id>` | Selecionar / editar / excluir |
| POST | `/telemetria/rotas/<id>/analisar` | (Re)executa a detecção de eventos de risco |
| GET | `/telemetria/rotas/<id>/grafico` | Dados para o gráfico (e análise por sensor) |
| GET | `/telemetria/rotas/<id>/resumo` | Dashboard (score + estatísticas) |
| GET | `/telemetria/rotas/<id>/trajeto` | Trajeto + eventos em GeoJSON (para o mapa) |
| POST | `/telemetria/rotas/comparar` | Comparar resumos de rotas |
| GET / POST | `/telemetria/leituras` | Listar (por rota) / cadastrar leituras |
| GET / PUT / DELETE | `/telemetria/leituras/<id>` | Selecionar / editar / excluir leitura |
| GET / POST | `/telemetria/eventos-risco` | Listar (filtros) / cadastrar eventos |
| GET / PUT / DELETE | `/telemetria/eventos-risco/<id>` | Selecionar / editar / excluir evento |
| GET | `/telemetria/limiares` | Ler os limiares (somente leitura) |
| GET | `/telemetria/sensores` | Catálogo de sensores/canais |

## Arquitetura em camadas

`routes` → `controllers` → `services` → `repositories` → `entities` → banco de dados.

- **Herança/polimorfismo:** `DetectorAnomalia` (abstrata) → `LimiteDetector`,
  `EstatisticoDetector`, `ModeloMLDetector` (cada um implementa `detectar`).
- **Encapsulamento:** atributos privados (`self.__repository`, `self.__service`).
- **Programação estruturada:** condições (validações), repetições (janelas/laços),
  listas e dicionários (padronização e payloads).

## Observações

- **Mapa e privacidade:** o trajeto é localização real. Ao compartilhar um relatório,
  prefira rotas de demonstração (em `apresentacao/dados_teste`) em vez de trajetos de
  casa/trabalho.
- **Atribuição:** os mapas usam tiles do OpenStreetMap, que exigem o crédito
  "© OpenStreetMap contributors" (já incluído no mapa e no relatório).
- **Uso dos tiles:** os tiles são baixados apenas para a área da rota, uma vez por
  relatório — uso pontual, compatível com a política de uso do OpenStreetMap.

## Comandos auxiliares (referência)

```bash
cd projeto_api
python seed.py            # importa os CSVs de dados/ (opcional; exige banco vazio)
python seed.py --reset    # apaga tudo e reimporta
python reanalisar.py      # reanalisa as rotas com os limiares atuais do JSON
python avaliar_ml.py      # métricas do detector de ML
python test_api.py        # testes de integração (com a API no ar)
python test_limpeza.py    # testes unitários da limpeza

cd ../projeto_interface
python gerar_relatorio.py 104          # relatório visual (HTML) sem abrir a GUI
python gerar_dados_teste.py            # gera os CSVs demo em apresentacao/dados_teste
python capturar_telas.py --sim         # recria as rotas demo e captura as telas
```
