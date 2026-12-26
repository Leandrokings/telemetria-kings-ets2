# 👑 Telemetria Kings — ETS2

Telemetria ao vivo para **Euro Truck Simulator 2**: velocidade, consumo e a **Nota do Frete** com o lucro estimado da entrega — no console ou num painel visual bonito, direto no seu PC.

<p align="center">
  <a href="https://github.com/Leandrokings/telemetria-kings-ets2/releases/download/v1.0/telemetria-ets2-pronto.zip"><img src="https://img.shields.io/badge/⬇️_BAIXAR_A_TELEMETRIA_KINGS-grátis-2ea44f?style=for-the-badge" alt="Baixar a Telemetria Kings"></a>
</p>

<p align="center">
  <img src="imagens/preview-painel.png" alt="Painel visual da Telemetria Kings com a Nota do Frete" width="800">
</p>

## O que faz

- **Console ao vivo** — velocidade, RPM, marcha, cruise control, combustível, consumo instantâneo e médio e odômetro, atualizando em tempo real
- **Painel visual** — o mesmo tema escuro e dourado do Painel Kings, com velocímetro grande e cartões; **responsivo**, se ajusta a telas pequenas (celular, tablet, segundo monitor) e serve como fonte de navegador no OBS pra mostrar na live
- **Nota do Frete estilo documento** — com um frete aceito, monta a nota com cara de conhecimento de frete da **Kings Transportes**: carga e peso, origem → destino, distância planejada/rodada/restante, prazo e os valores itemizados
- **Lucro estimado de verdade** — frete bruto **− dano da carga − diesel do frete − pedágios pagos**, com lucro por km e por hora (relógio do jogo) e alerta de **RISCO DE ATRASO** quando o ritmo atual não entrega no prazo
- **Recibo por frete** — quando a entrega termina, a nota vira um **recibo com carimbo de ENTREGUE** no painel e uma cópia em texto fica salva na pasta `recibos`, formando o histórico dos fretes
- **Dano do caminhão sempre visível** — motor, transmissão, cabine, chassi e rodas, com o custo estimado de reparo, mesmo sem frete; o dano da carga aparece com frete ativo ou com o reboque acoplado

<p align="center">
  <img src="imagens/preview-recibo.png" alt="Recibo do frete com carimbo de entregue" width="800">
</p>

<p align="center">
  <img src="imagens/preview-painel-pequena.png" alt="Painel em tela pequena, sem frete, com o dano do caminhão visível" width="360">
</p>

## Como baixar

Clique no botão verde de download no topo desta página, ou vá até a página de [**Releases**](../../releases) e baixe o `telemetria-ets2-pronto.zip` da versão mais recente. Dentro dele tem tudo pronto, é só instalar.

## Como usar

1. **Instale** — extraia o zip e dê dois cliques em `instalar.bat` (só precisa fazer uma vez). Ele coloca o plugin dentro do ETS2 e cria os atalhos na área de trabalho.
2. **Abra o ETS2** e entre no caminhão (vai aparecer um aviso de que o SDK foi ativado — é só dar OK).
3. **Abra a telemetria** pelo atalho `Telemetria ETS2` e, se quiser o visual bonito, o atalho `Painel Telemetria Kings` (o console precisa ficar aberto junto — é ele que alimenta o painel).

## Ajustes

- O **preço do diesel** usado na conta do lucro (padrão € 1,60/litro) e as **taxas de reparo** estimadas podem ser ajustados no topo do arquivo `telemetria-ets2.ps1`, na parte "AJUSTES".
- Se abrir a telemetria no meio de um frete, o diesel e a distância contam a partir da abertura.

## Requisitos

- Windows 10 ou 11
- Euro Truck Simulator 2 (Steam)

## Arquivos do projeto

- `arquivos/` — os arquivos do pacote: o script `telemetria-ets2.ps1`, o painel `painel-telemetria.html`, o plugin `scs-telemetry.dll`, os atalhos `.bat` e o `LEIA-ME.txt`
- `imagens/` — as prévias do painel usadas nesta página
- `plugin-src/` — a biblioteca de leitura da telemetria (SCSSdkClient), baseada no exemplo aberto da SCS Telemetry SDK

## Créditos

Feito por **Leandro Kings**
- O plugin de telemetria é baseado no **exemplo aberto da SCS Telemetry SDK** (a dll `scs-telemetry.dll` é a do pacote de exemplos do SDK, e a biblioteca de leitura em `plugin-src/` é a SCSSdkClient desse mesmo ecossistema).
- 📷 Instagram: [@kings_leandro](https://www.instagram.com/kings_leandro)
- ❤️ Donate: [livepix.gg/leandrokings](https://livepix.gg/leandrokings)

## Aviso legal

Projeto de fã, sem nenhuma afiliação com a SCS Software. Use por sua conta e risco.
