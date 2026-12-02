# 🎬 ClipSqueeze

🇧🇷 Português | 🇺🇸 [English](README.en.md)

**Compressão de vídeo inteligente, direto do seu terminal PowerShell — CPU ou GPU, perfis com intenção real, e do jeito que você realmente usa: sem precisar decorar flag nenhuma do FFmpeg.**

<p align="center">
  <img src="https://img.shields.io/badge/PowerShell-5.1%2B-5391FE?logo=powershell&logoColor=white" alt="PowerShell 5.1+">
  <img src="https://img.shields.io/badge/FFmpeg-required-007808" alt="FFmpeg required">
  <img src="https://img.shields.io/badge/platform-Windows%2010%2F11-0078D6?logo=windows&logoColor=white" alt="Windows 10/11">
  <img src="https://img.shields.io/badge/license-MIT-yellow.svg" alt="License: MIT">
  <img src="https://img.shields.io/badge/GPU-AMD%20AMF-ED1C24?logo=amd&logoColor=white" alt="AMD AMF">
  <img src="https://img.shields.io/badge/GPU-NVIDIA%20NVENC-76B900?logo=nvidia&logoColor=white" alt="NVIDIA NVENC">
</p>

---

## 💡 Por que este projeto existe

Comprimir um vídeo rápido pra mandar no Discord ou no WhatsApp não devia exigir que você saiba a diferença entre CRF e QP, o que é um preset `veryslow`, ou por que seu arquivo de 200MB simplesmente não passa no limite de upload de ninguém.

**ClipSqueeze** gira em torno de uma única função PowerShell, `comprimir`, que vira uma camada de abstração em cima do FFmpeg: você diz **onde** processar (CPU ou GPU), **como** quer priorizar (velocidade, equilíbrio, eficiência ou qualidade) e, se quiser, **quanto** o arquivo final pode pesar. O script cuida do resto.

```powershell
comprimir nvidia "gravacao_reuniao" efficient 40mb
```

Isso é tudo que você precisa saber pra usar.

---

## 📑 Sumário

- [Recursos](#-recursos)
- [Como funciona](#-como-funciona)
- [Requisitos](#️-requisitos)
- [Instalação](#-instalação)
- [Atualização e desinstalação](#atualização-e-desinstalação)
- [Uso](#-uso)
- [Processamento em lote](#processamento-em-lote)
- [Configuração](#configuração)
- [Perfis de compressão](#️-perfis-de-compressão)
- [Limite de tamanho](#-limite-de-tamanho)
- [Exemplo em ação](#-exemplo-em-ação)
- [Tratamento de erros](#-tratamento-de-erros)
- [Desafios técnicos superados](#-desafios-técnicos-superados)
- [Limitações conhecidas](#-limitações-conhecidas)
- [Roadmap](#️-roadmap)
- [Contribuindo](#-contribuindo)
- [Licença](#-licença)

---

## ✨ Recursos

- 🔍 **Detecção automática de arquivo** — cole o nome do vídeo sem extensão, o script encontra o arquivo certo sozinho.
- 📊 **Painel de progresso real** — barra que preenche, tempo decorrido, tempo restante estimado e velocidade de codificação, tudo ao vivo.
- ⚡ **CPU ou GPU** — codifique em HEVC via `libx265` ou use AMD AMF e NVIDIA NVENC com HEVC, H.264 ou AV1, conforme os encoders disponíveis.
- 🎚️ **Perfis com intenção, não presets crus** — `fast`, `balanced`, `efficient` e `quality` significam a mesma coisa independente do acelerador escolhido.
- 📦 **Limite de tamanho opcional** — informe `40mb` para calcular o bitrate-alvo a partir da duração do vídeo e aplicar uma margem de segurança em uma única codificação.
- 🛠️ **Auto-diagnóstico do FFmpeg** — verifica se `ffmpeg`/`ffprobe` estão instalados e oferece instalar via `winget` na hora, se faltar algo.
- 🧯 **Diagnóstico de codificação** — erros do FFmpeg podem ser registrados em log para análise.
- **Privacidade** — remove por padrão tags descritivas do vídeo gerado, como localização, autor, comentários e títulos de capítulos.

---

## 🧠 Como funciona

A ideia central é separar **intenção** de **implementação**. Você nunca fala com o FFmpeg diretamente — fala com um perfil, e o perfil sabe traduzir isso pro encoder certo.

```mermaid
flowchart LR
    A["Usuário<br/>acelerador + perfil + limite"] --> B["Validação<br/>arquivo, perfil, acelerador, encoder"]
    B --> C{"Tem limite<br/>de tamanho?"}
    C -- não --> D["Configuração normal<br/>do perfil (qualidade-alvo)"]
    C -- sim --> E["ffprobe: duração"]
    E --> F["Calcula orçamento de bits<br/>+ margem de segurança"]
    F --> G["Divide entre vídeo e áudio"]
    G --> H["Monta bitrate-alvo"]
    D --> I["FFmpeg — uma única codificação"]
    H --> I
    I --> J["Arquivo comprimido"]
```

Com um limite como `40mb`, o script aplica a margem de segurança configurada, reserva o bitrate de áudio e usa o restante como bitrate-alvo de vídeo em **uma única codificação**. O tamanho resultante depende do encoder e do contêiner.

---

## 🛠️ Requisitos

- Windows 10 (1809+) ou Windows 11
- PowerShell 5.1 ou superior
- `ffmpeg` e `ffprobe` no `PATH`. O instalador pode instalar o pacote `Gyan.FFmpeg` pelo WinGet com sua confirmação. [Distribuição do FFmpeg](https://www.gyan.dev/ffmpeg/builds/)
- Para GPU, uma placa e um driver com suporte a AMD AMF ou NVIDIA NVENC, além do encoder correspondente no FFmpeg. A codificação em AV1 depende de suporte específico no hardware.

---

## 📦 Instalação

Para instalar a partir do código-fonte, clone o repositório e execute o instalador no PowerShell em que pretende usar o ClipSqueeze.

```powershell
git clone https://github.com/EduardoLopes085/ClipSqueeze.git
Set-Location ClipSqueeze
.\install.ps1
```

Quando houver um pacote oficial, você também poderá extrair o ZIP e executar `.\install.ps1` dentro da pasta extraída. [GitHub Releases](https://github.com/EduardoLopes085/ClipSqueeze/releases)

O instalador copia o script principal para `%LOCALAPPDATA%\ClipSqueeze`, cria a configuração inicial e adiciona o carregamento ao perfil do PowerShell atual. Abra uma nova sessão no mesmo host para usar `comprimir`. O instalador solicita confirmação se precisar alterar a política de execução do usuário ou instalar o FFmpeg.

Para uso manual, mantenha `ClipSqueeze.ps1` em uma pasta de sua escolha e carregue-o na sessão com o comando abaixo. Para carregá-lo automaticamente, inclua a mesma linha no seu `$PROFILE`.

```powershell
. "C:\caminho\para\ClipSqueeze.ps1"
```

## Atualização e desinstalação

Para atualizar uma instalação gerenciada, execute `.\update.ps1` na pasta extraída do ZIP oficial assinado. O atualizador confere a assinatura e o hash da nova versão antes de substituir o script principal. Para atualizar uma instalação manual, substitua a cópia de `ClipSqueeze.ps1` por uma versão de confiança. [Atualizações oficiais](https://github.com/EduardoLopes085/ClipSqueeze/blob/main/docs/ci-cd.md#atualizações-oficiais)

Para remover uma instalação gerenciada, execute o comando abaixo na pasta do pacote ou do checkout.

```powershell
.\uninstall.ps1 -KeepFfmpeg
```

O desinstalador remove a instalação gerenciada e a integração no perfil. Use `-KeepFfmpeg` para manter o FFmpeg mesmo que ele tenha sido instalado pelo ClipSqueeze.

---

## 🚀 Uso

```powershell
comprimir <acelerador> <arquivo> [perfil] [limite] [-codec <codec>] [-container <container>] [-resolution <preset>] [-Metadata clean|preserve] [-Force]
```

> O comando "oficial" é `Compress-Video` (segue a convenção Verbo-Substantivo do PowerShell, a mesma de `Compress-Archive`) — o alias `comprimir` funciona exatamente igual e é o nome pensado pro uso do dia a dia.

| Parâmetro | Obrigatório | Valores aceitos | Padrão |
|---|---|---|---|
| `acelerador` | ✅ | `cpu`, `amd`, `nvidia` | — |
| `arquivo` | ✅ | Nome ou caminho do vídeo (com ou sem extensão) | — |
| `perfil` | ❌ | `fast`, `balanced`, `efficient`, `quality` | `balanced` |
| `limite` | ❌ | Limite-alvo em MB decimais, como `40mb` | Qualidade-alvo do perfil |
| `-codec` | ❌ | `hevc`, `h264`, `av1` em GPU | `hevc` |
| `-container` | ❌ | `mp4`, `mkv`, `mov` | `mp4` |
| `-resolution` | ❌ | `hd`, `fhd`, `qhd`, `4k` | Escala padrão do acelerador |
| `-Metadata` | ❌ | `clean` ou `preserve` | `clean` |
| `-Force` | ❌ | Autoriza sobrescrita e recompressão sem perguntas | Desativado |
| `-StopOnError` | ❌ | Interrompe a fila na primeira falha | Desativado |
| `-PassThru` | ❌ | Retorna um objeto com o resultado de cada arquivo | Desativado |

Cada preset de resolução define o lado maior em pixels, em vídeos horizontais e verticais. Os padrões são 1280 para `hd`, 1920 para `fhd`, 2560 para `qhd` e 3840 para `4k`. Um preset explícito pode ampliar a imagem e as dimensões são ajustadas para valores pares.

### Exemplos

```powershell
# Compressão simples, perfil balanceado, sem restrição de tamanho
comprimir cpu "gravacao_reuniao"

# AMD com H.264 e resolução HD
comprimir amd "gravacao_reuniao" quality -codec h264 -resolution hd

# NVIDIA com HEVC mirando um limite de 40 MB
comprimir nvidia "gravacao_reuniao" efficient 40mb -container mkv

# CPU rápido, pra um preview descartável
comprimir cpu "gravacao_reuniao" fast

# Sobrescreve a saída existente sem pedir confirmação
comprimir cpu "gravacao_reuniao" -Force
```

Repare que você não precisa digitar a extensão do arquivo — se `gravacao_reuniao.mp4` existir na pasta atual, o script encontra sozinho.

Para usar `-Force` em automação, informe o acelerador e o arquivo e deixe `ffmpeg` e `ffprobe` disponíveis no `PATH`. A saída continua passando pelas verificações de caminho e integridade antes de substituir um arquivo existente.

Falhas em `-Force` geram exceções. Use `try/catch` para tratá-las em scripts. Uma exceção sem tratamento em `powershell.exe -File` ou `pwsh -File` encerra o processo com código de falha.

## Processamento em lote

Informe um wildcard ou uma lista de caminhos para processar vídeos em fila sequencial.

```powershell
comprimir cpu ".\gravacoes\*.mp4" balanced 40mb -Force
comprimir nvidia @("reuniao.mp4", "apresentacao.mkv") -resolution hd -PassThru
```

A lista é resolvida antes da compressão, ordenada por caminho e deduplicada. Wildcards consideram as extensões de vídeo suportadas e excluem arquivos com o sufixo de saída configurado. Um caminho literal existente tem prioridade sobre a interpretação de wildcard. A busca fica no diretório indicado.

Se um padrão ficar sem correspondências ou dois arquivos gerarem destinos conflitantes, a operação é interrompida antes da compressão. O limite de tamanho é aplicado a cada vídeo. Durante a execução, uma falha permite continuar a fila, e `-StopOnError` interrompe no primeiro erro. Cancelar uma confirmação marca o item como ignorado.

`-PassThru` retorna `Entrada`, `Saida`, `Status`, `Tempo` e `Erro` por item processado. Os status são `Concluido`, `Ignorado` e `Falhou`. Uma fila com falhas gera um erro ao final, ou uma exceção com `-Force` ou `-StopOnError`. Em automação, capture os resultados à medida que chegam pelo pipeline. A fila permanece em memória durante a execução.

## Configuração

O `config.json` fica ao lado de `ClipSqueeze.ps1`. Em uma instalação gerenciada, edite `%LOCALAPPDATA%\ClipSqueeze\config.json` e abra uma nova sessão para carregar as alterações. Na instalação manual, você pode usar o [config.json de exemplo](config.json). Chaves omitidas usam os padrões internos.

| Seção | O que configura |
|---|---|
| `defaults` | Perfil, codec da GPU, contêiner e preset de resolução. Informe o acelerador em cada comando. |
| `output` | Sufixo, pasta de destino e permissão de sobrescrita. O padrão grava na pasta de origem com sufixo `_comprimido` e pede confirmação antes de sobrescrever. |
| `resolutionPresets` e `profileOverrides` | Tamanho do lado maior e ajustes dos perfis por acelerador. |
| `audio` e `bitrateCalc` | Codec e bitrate de áudio, margem de segurança e aviso de bitrate baixo. |
| `metadata.mode` | Política de tags da saída. Use `preserve` para manter a cópia padrão do FFmpeg. |
| `notifications` e `logging` | Notificações no Windows e gravação dos logs do FFmpeg. |

No modo `clean`, o ClipSqueeze remove tags descritivas na mesma passada de compressão e valida o arquivo temporário antes de publicá-lo. A limpeza mantém os marcadores de início dos capítulos e os códigos de idioma válidos aceitos pelo contêiner. Tags técnicas geradas pelo FFmpeg podem aparecer na saída. A verificação abrange as tags do contêiner, das faixas e dos capítulos expostas pelo `ffprobe`. Informações visíveis ou audíveis continuam no conteúdo.

Para manter a cópia padrão de metadados em uma compressão específica, execute o comando abaixo.

```powershell
comprimir cpu "video.mp4" -Metadata preserve
```

---

## 🎛️ Perfis de compressão

Cada perfil representa uma **intenção**, implementada de forma diferente dependendo do acelerador escolhido:

| Perfil | Intenção | CPU (`libx265`) | AMD (`hevc_amf`) | NVIDIA (`hevc_nvenc`) |
|---|---|---|---|---|
| `fast` | Codificação rápida | `veryfast`, CRF 27 | `speed`, QVBR 32 | `p2`, CQ 32 |
| `balanced` *(padrão)* | Equilíbrio entre tempo, qualidade e tamanho | `medium`, CRF 23 | `balanced`, QVBR 26 | `p4`, CQ 26 |
| `efficient` | Mais tempo de processamento para melhorar a eficiência | `veryslow`, CRF 23 | `quality`, QVBR 23 | `p6`, CQ 26 |
| `quality` | Prioriza fidelidade visual | `slow`, CRF 18 | `quality`, QVBR 18 | `p7`, CQ 20 |

Os valores da tabela são os padrões para HEVC sem limite de tamanho. Com um limite, o script usa o bitrate calculado para controlar a taxa. H.264 e AV1 têm ajustes próprios nos perfis de GPU.

---

## 📏 Limite de tamanho

Quando você passa algo como `40mb`, o script segue este raciocínio:

```mermaid
flowchart TD
    A["Limite: 40 MB"] --> B["Converter para bits<br/>40MB × 8 = 320 Mbit"]
    B --> C["Obter duração real<br/>via ffprobe"]
    C --> D["Bitrate total = bits / duração"]
    D --> E["Aplicar margem de segurança<br/>(8% por padrão)"]
    E --> F["Reservar o bitrate de áudio<br/>(128 kbps por padrão)"]
    F --> G["Bitrate de vídeo restante"]
    G --> H["Uma única codificação<br/>com esse bitrate-alvo"]
```

O comando interpreta `mb` em MB decimais, com 1 MB igual a 1.000.000 de bytes. Se a codificação ultrapassar o limite mesmo com a margem, a operação falha, remove a saída temporária e preserva o destino existente. Não há uma segunda codificação automática.

---

## 🖥️ Exemplo em ação

```powershell
comprimir cpu ".\gravacao_reuniao.mp4" balanced -resolution hd
```

Com a configuração padrão, o comando gera `gravacao_reuniao_comprimido.mp4` na mesma pasta do original. O resumo no terminal mostra os tamanhos original e final e a porcentagem de redução.

---

## 🧯 Tratamento de erros

- **FFmpeg ausente** → o script detecta e oferece instalar via `winget` (pacote `Gyan.FFmpeg`) na hora, sem precisar sair do terminal.
- **Encoder de GPU indisponível** → o script verifica se o FFmpeg lista o encoder do acelerador e codec escolhidos. Falhas de driver ou hardware também podem aparecer durante a codificação.
- **Falha na codificação** → com os logs ativados, o script tenta salvar o `stderr` do FFmpeg como `<nome>_erro_compressao.log`, na pasta do vídeo ou na pasta configurada.
- **Arquivo de saída já existe** → por padrão, o script pede confirmação antes de sobrescrever. A saída temporária precisa passar pela validação do `ffprobe` antes de ser publicada no destino.
- **Limite de tamanho inviável** → se o limite informado for pequeno demais para a duração do vídeo, o script recusa a compressão em vez de gerar um arquivo inutilizável.

A compressão usa a primeira faixa de vídeo que não seja capa e a primeira faixa de áudio, quando houver. Legendas e faixas de dados não são copiadas. A sondagem tem prazo de 30 segundos e limite de 1 MB de caracteres de JSON. FFmpeg e FFprobe usam uma [lista de protocolos permitidos](https://ffmpeg.org/ffmpeg-protocols.html#Protocol-Options) restrita a `file`, impedindo que uma mídia abra URLs HTTP, TCP ou outros protocolos aninhados.

---

## 🐛 Desafios técnicos superados

Alguns bugs que apareceram durante o desenvolvimento e valem registrar, porque não eram óbvios:

- **Parsing sensível a localidade (locale)**: em sistemas configurados em `pt-BR`, `[double]::TryParse("33.003000")` interpreta o ponto como separador de milhar, não decimal — transformando 33 segundos em ~33 milhões. A correção foi forçar `CultureInfo.InvariantCulture` em toda conversão numérica vinda do `ffprobe`/`ffmpeg`.
- **Falso positivo de erro**: `Start-Process -PassThru` no PowerShell pode retornar `.ExitCode = $null` mesmo após uma execução bem-sucedida, se o handle do processo não for acessado logo após o `Start-Process`. Resolvido acessando `$proc.Handle` explicitamente.
- **Progresso instável entre builds do FFmpeg**: o leitor aceita apenas registros completos, usa `out_time_us` com a duração da faixa de vídeo e recorre ao contador de frames quando necessário. O percentual mantém as casas decimais e só chega a 100% quando o FFmpeg encerra com sucesso. O tempo restante usa o avanço observado com suavização.
- **Metadados de duração incorretos em clipes cortados**: vídeos recortados por ferramentas de gravação (ex: Radeon ReLive) às vezes preservam metadados de duração da gravação original, não do clipe cortado — inflando o denominador do cálculo de progresso silenciosamente.

---

## ⚠️ Limitações conhecidas

- O caminho por CPU usa HEVC (H.265) via `libx265`. A escolha de H.264 ou AV1 exige um encoder de GPU compatível.
- Os aceleradores de GPU disponíveis são AMD AMF e NVIDIA NVENC. Intel Quick Sync ainda não é suportado.
- Sem `-resolution` ou um preset na configuração, o vídeo mantém a proporção e é ajustado para caber em 1920×1080 sem ampliar o original.
- Os aceleradores AMD e NVIDIA usam a CPU para decodificar e redimensionar o vídeo. A codificação usa AMF ou NVENC na GPU.

---

## 🗺️ Roadmap

- [x] Seleção de H.264, HEVC e AV1 em GPU
- [x] Suporte a NVIDIA (NVENC)
- [x] Manipulação do container de saída (mp4 / mkv / mov)
- [x] Notificação nativa do Windows ao concluir a compressão
- [x] Tradução de erros conhecidos do FFmpeg (ex: driver de GPU desatualizado) em dicas legíveis
- [x] Presets de resolução de saída via `-resolution`
- [ ] Suporte a Intel Quick Sync
- [x] Limpeza de tags descritivas do vídeo final
- [ ] Publicar como módulo PowerShell (`.psd1`) na PowerShell Gallery
- [x] Flag `-Force` para compressão não interativa
- [ ] Compressão de um trecho específico do vídeo (corte por tempo inicial/final)
- [x] Suporte a lote com wildcards e fila sequencial

---

## 🤝 Contribuindo

Abra pull requests de contribuição para `development` e use o modelo do PR para descrever a mudança e como testá-la. Para mudanças maiores, abra uma issue primeiro descrevendo o que você gostaria de alterar.

A CI valida os workflows, monta o pacote e testa a compressão em CPU e o ciclo de instalação no PowerShell 5.1 e 7. A publicação oficial parte da `main` e exige um pacote assinado. [Guia de CI/CD](https://github.com/EduardoLopes085/ClipSqueeze/blob/main/docs/ci-cd.md)

---

## 📄 Licença

Distribuído sob a licença MIT. Veja [LICENSE](LICENSE) para mais detalhes.

---

<p align="center">Feito com PowerShell, FFmpeg e um número desconfortável de horas debugando bug de locale.</p>
