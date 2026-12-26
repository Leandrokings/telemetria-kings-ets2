# ============================================================
#  Telemetria ETS2 - Leandro Kings
#  Mostra velocidade, quilometragem e a NOTA DO FRETE
#  (lucro estimado do frete atual = bruto - dano da carga
#  - diesel - pedagios) em tempo real, lendo a memoria
#  compartilhada do plugin SCS Telemetry
#  (scs-telemetry.dll, RenCloud) instalado no jogo.
#  O dano do caminhao aparece sempre; quando um frete
#  termina, a nota final vira RECIBO (painel + .txt salvo
#  na pasta recibos, ao lado deste script).
#
#  Uso: abre o Euro Truck Simulator 2, entra no caminhao e
#  roda este script (ou o telemetria-ets2.bat).
#  Para sair: Ctrl + C
# ============================================================

# ------------------------------------------------------------
#  AJUSTES (pode trocar os valores aqui)
# ------------------------------------------------------------
# Preco do diesel usado na conta do lucro (euro por litro).
# E o preco medio pago nos postos do jogo - troca aqui se
# quiser deixar a conta mais perto do seu gasto real.
$PRECO_DIESEL = 1.60

# Custo ESTIMADO de reparo de cada parte do caminhao, em euro
# para 100% de dano daquela parte. A telemetria NAO informa o
# preco do conserto, entao sao estimativas ajustaveis - muda
# aqui se na sua oficina custar mais ou menos. O reparo entra
# na nota so como informacao ("se for consertar agora") e NAO
# e descontado do lucro.
$REPARO_MOTOR       = 12000
$REPARO_TRANSMISSAO = 8000
$REPARO_CABINE      = 6000
$REPARO_CHASSI      = 7000
$REPARO_RODAS       = 3000

$MAP_NAME = 'Local\SCSTelemetry'
$MAP_SIZE = 32768

# Arquivo que alimenta o painel visual (painel-telemetria.html).
# Fica na mesma pasta deste script e e regravado a cada leitura.
# Se a gravacao falhar, o console segue funcionando do mesmo
# jeito - o visual e so um extra, nunca pode derrubar a leitura.
$DADOS_JS = Join-Path $PSScriptRoot 'dados.js'

# Pasta onde fica salvo o recibo .txt de cada frete encerrado
# (historico dos fretes, um arquivo por frete).
$PASTA_RECIBOS = Join-Path $PSScriptRoot 'recibos'
$PTBR = [System.Globalization.CultureInfo]'pt-BR'
$EURO = [char]0x20AC

# ------------------------------------------------------------
#  Offsets (posicao em bytes) dentro da memoria compartilhada.
#  Origem de TODOS: o layout sequencial da fonte do plugin
#  (src/SCSSdkConvert.cs), que le os campos zona por zona.
#  Inicio das zonas: 0, 40, 500, 700, 1500, 1640, 2000,
#  2200, 2300, 4000, 4200, 4300, 4400, 6000.
#  A tabela foi conferida contra os offsets que ja funcionavam:
#  marcha 508, velocidade 948, RPM 952, combustivel 1000,
#  consumo medio 1004 e odometro 1056 - todos batem.
# ------------------------------------------------------------
$OFF_SDK_ACTIVE = 0     # bool  - zona 1  - SdkActive (plugin ativo no jogo)
$OFF_PAUSED     = 4     # bool  - zona 1  - Paused (jogo pausado)
$OFF_GEAR       = 508   # int   - zona 3  - GearDashboards (marcha no painel)

# Zona 2 (uint, base 40) - tempos e dados gerais do frete
$OFF_GAME_TIME     = 64   # uint - CommonValues.GameTime (minutos do relogio do jogo)
$OFF_DELIVERY_TIME = 88   # uint - JobValues.DeliveryTime (minuto do jogo em que vence o prazo)
$OFF_PLANNED_DIST  = 100  # uint - JobValues.PlannedDistanceKm (distancia planejada do frete, km)

# Zona 4 (float, base 700) - caminhao, dano, navegacao e carga
$OFF_CARGO_MASS = 748   # float - JobValues.CargoValues.Mass (peso da carga, kg)
$OFF_SPEED      = 948   # float - velocidade em m/s
$OFF_RPM        = 952   # float - rotacao do motor
$OFF_CRUISE     = 988   # float - piloto automatico em m/s
$OFF_FUEL       = 1000  # float - combustivel em litros
$OFF_FUEL_AVG   = 1004  # float - consumo medio do painel (em L/km; x100 = L/100km)
$OFF_DMG_ENGINE       = 1036  # float - DamageValues.Engine (0..1)
$OFF_DMG_TRANSMISSION = 1040  # float - DamageValues.Transmission (0..1)
$OFF_DMG_CABIN        = 1044  # float - DamageValues.Cabin (0..1)
$OFF_DMG_CHASSIS      = 1048  # float - DamageValues.Chassis (0..1)
$OFF_DMG_WHEELS       = 1052  # float - DamageValues.WheelsAvg (media das rodas, 0..1)
$OFF_ODOMETER   = 1056  # float - odometro em km
$OFF_NAV_DISTANCE = 1060  # float - NavigationValues.NavigationDistance (distancia da rota, metros)
$OFF_NAV_TIME     = 1064  # float - NavigationValues.NavigationTime (tempo da rota, segundos)
$OFF_CARGO_DAMAGE = 1468  # float - JobValues.CargoValues.CargoDamage (dano da carga, 0..1)

# Zona 5 (bool, base 1500)
$OFF_CARGO_LOADED = 1564  # bool - JobValues.CargoLoaded (carga ja carregada)

# Zona 9 (texto UTF-8, 64 bytes por campo, base 2300)
$OFF_CARGO_ID       = 2556  # JobValues.CargoValues.Id
$OFF_CARGO_NAME     = 2620  # JobValues.CargoValues.Name
$OFF_CITY_DEST_ID   = 2684  # JobValues.CityDestinationId
$OFF_CITY_DEST      = 2748  # JobValues.CityDestination
$OFF_COMPANY_DEST   = 2876  # JobValues.CompanyDestination
$OFF_CITY_SOURCE_ID = 2940  # JobValues.CitySourceId
$OFF_CITY_SOURCE    = 3004  # JobValues.CitySource
$OFF_COMPANY_SOURCE = 3132  # JobValues.CompanySource

# Zona 10 (base 4000)
$OFF_JOB_INCOME = 4000  # ulong - JobValues.Income (valor bruto do frete, em euro)

# Zona 11 (long, base 4200) - valores dos eventos de gameplay
$OFF_DELIVERED_REVENUE = 4208  # long - GamePlay.JobDelivered.Revenue (receita paga na entrega)
$OFF_TOLLGATE_PAY      = 4224  # long - GamePlay.TollgateEvent.PayAmount (valor do ultimo pedagio pago)

# Zona 12 (bool, base 4300) - sinais dos eventos especiais
# A biblioteca de referencia do plugin (src/SCSSdkTelemetry.cs) trata
# esses bool como SINAIS que mudam de estado a cada evento - e assim
# que detectamos pedagio novo, entrega e cancelamento.
$OFF_EV_JOB_CANCELLED = 4302  # bool - SpecialEventsValues.JobCancelled
$OFF_EV_JOB_DELIVERED = 4303  # bool - SpecialEventsValues.JobDelivered
$OFF_EV_TOLLGATE      = 4305  # bool - SpecialEventsValues.Tollgate

# Zona 14 (base 6000) - reboques (TrailerValues[0])
# Registro de cada reboque (pelo layout de GetTrailer em
# src/SCSSdkConvert.cs): 5 listas de 16 bool das rodas = 80 bytes,
# entao Attached e o byte 80 do registro; depois vem a regiao uint
# (bytes 84..151 do registro) e DamageValues.Cargo e o primeiro
# float, no byte 152 do registro.
$OFF_TRAILER_ATTACHED  = 6080  # bool  - TrailerValues[0].Attached (reboque acoplado)
$OFF_TRAILER_CARGO_DMG = 6152  # float - TrailerValues[0].DamageValues.Cargo (dano da carga no reboque)

# REGRA DO DANO DA CARGA (console e painel seguem a mesma):
# a telemetria NAO tem canal de "reboque proprio" (o SDK da SCS nao
# expoe a propriedade do reboque), entao usamos o reboque ACOPLADO
# como aproximacao: fora de frete, reboque acoplado na pratica e o
# reboque do proprio jogador (reboque de empresa so fica acoplado
# durante o frete dele). Resultado: o dano da carga aparece quando
# ha frete ativo OU reboque acoplado; o dano do CAMINHAO aparece
# sempre que o jogo esta conectado.

function Abrir-Memoria {
    try {
        $mmf = [System.IO.MemoryMappedFiles.MemoryMappedFile]::OpenExisting($MAP_NAME)
        return $mmf.CreateViewAccessor(0, $MAP_SIZE)
    } catch {
        return $null
    }
}

# Le um campo de texto da memoria (UTF-8, termina no byte zero),
# do mesmo jeito que a fonte do plugin le (GetString).
function Ler-Texto {
    param($View, [int]$Offset, [int]$Tamanho = 64)
    $bytes = New-Object System.Collections.Generic.List[byte]
    for ($i = 0; $i -lt $Tamanho; $i++) {
        $b = $View.ReadByte($Offset + $i)
        if ($b -eq 0) { break }
        $bytes.Add($b)
    }
    if ($bytes.Count -eq 0) { return '' }
    return [System.Text.Encoding]::UTF8.GetString($bytes.ToArray()).Trim()
}

function Limita {
    param([double]$Valor, [double]$Min, [double]$Max)
    if ($Valor -lt $Min) { return $Min }
    if ($Valor -gt $Max) { return $Max }
    return $Valor
}

# Formata valor em euro com separador de milhar pt-BR (ex.: 12.345)
function Moeda {
    param([double]$Valor)
    return ($EURO + ' ' + $Valor.ToString('N0', $PTBR))
}

# Formata valor em euro com 2 casas (ex.: lucro por km/hora)
function Moeda2 {
    param([double]$Valor)
    return ($EURO + ' ' + $Valor.ToString('N2', $PTBR))
}

function Pct {
    param([double]$Fracao)
    return (($Fracao * 100).ToString('N1', $PTBR) + '%')
}

# Formata uma duracao em minutos (do relogio do jogo ou da rota)
function Formata-Duracao {
    param([double]$Minutos)
    if ($Minutos -lt 0) { $Minutos = 0 }
    $total = [int][math]::Floor($Minutos)
    $d = [int][math]::Floor($total / 1440)
    $h = [int][math]::Floor(($total % 1440) / 60)
    $m = $total % 60
    if ($d -gt 0) { return ('{0}d {1}h {2}min' -f $d, $h, $m) }
    if ($h -gt 0) { return ('{0}h {1}min' -f $h, $m) }
    return ('{0}min' -f $m)
}

# Grava o estado atual em dados.js (window.DADOS = {...}) para o
# painel visual. Qualquer erro e ignorado de proposito: o visual
# nunca pode derrubar a telemetria do console.
function Gravar-DadosJs {
    param([System.Collections.IDictionary]$Dados)
    try {
        $json = ConvertTo-Json $Dados -Depth 6 -Compress
        $tmp = $DADOS_JS + '.tmp'
        [System.IO.File]::WriteAllText($tmp, ('window.DADOS = ' + $json + ';'), (New-Object System.Text.UTF8Encoding $false))
        Move-Item -LiteralPath $tmp -Destination $DADOS_JS -Force -ErrorAction Stop
    } catch { }
}

# Salva o recibo de um frete encerrado na pasta recibos (um .txt
# por frete, com cara de documento). Qualquer erro e ignorado:
# salvar recibo nunca pode derrubar a telemetria.
function Salvar-ReciboTxt {
    param([System.Collections.IDictionary]$Rec)
    try {
        if (-not (Test-Path $PASTA_RECIBOS)) {
            New-Item -ItemType Directory -Path $PASTA_RECIBOS | Out-Null
        }
        $nome = 'recibo-{0}.txt' -f (Get-Date -Format 'yyyy-MM-dd-HHmmss')
        $caminho = Join-Path $PASTA_RECIBOS $nome
        $linhas = @(
            '======================================================'
            '        CONHECIMENTO DE FRETE - KINGS TRANSPORTES'
            '======================================================'
            ('Status .........: {0}' -f $Rec.status)
            ('Encerrado em ...: {0} (hora real)' -f $Rec.fimHora)
            ''
            ('Carga ..........: {0} ({1} t)' -f $Rec.carga, ([double]$Rec.pesoT).ToString('N1', $PTBR))
            ('Origem .........: {0} - {1}' -f $Rec.origemEmpresa, $Rec.origemCidade)
            ('Destino ........: {0} - {1}' -f $Rec.destinoEmpresa, $Rec.destinoCidade)
            ('Distancia ......: {0} km (rodados {1} km)' -f [math]::Round([double]$Rec.distTotalKm), [math]::Round([double]$Rec.distRodadaKm))
            ('Tempo no frete .: {0} (relogio do jogo)' -f (Formata-Duracao ([double]$Rec.tempoFreteMin)))
            ''
            ('Frete bruto ............: {0}' -f (Moeda ([double]$Rec.bruto)))
            ('Dano na carga ({0}) ...: - {1}' -f (Pct ([double]$Rec.danoCarga)), (Moeda ([double]$Rec.descontoDano)))
            ('Diesel ({0} L) .........: - {1}' -f ([double]$Rec.litrosDiesel).ToString('N1', $PTBR), (Moeda ([double]$Rec.custoDiesel)))
        )
        if ([int]$Rec.pedagiosQtd -gt 0) {
            $linhas += ('Pedagios ({0}) ..........: - {1}' -f [int]$Rec.pedagiosQtd, (Moeda ([double]$Rec.pedagiosTotal)))
        }
        $linhas += '------------------------------------------------------'
        $linhas += ('LUCRO FINAL ............: {0}' -f (Moeda ([double]$Rec.lucro)))
        if ($null -ne $Rec.lucroKm)   { $linhas += ('Lucro por km ...........: {0}' -f (Moeda2 ([double]$Rec.lucroKm))) }
        if ($null -ne $Rec.lucroHora) { $linhas += ('Lucro por hora (jogo) ..: {0}' -f (Moeda2 ([double]$Rec.lucroHora))) }
        $linhas += '======================================================'
        [System.IO.File]::WriteAllText($caminho, ($linhas -join "`r`n"), (New-Object System.Text.UTF8Encoding $true))
    } catch { }
}

Clear-Host
Write-Host '=== Telemetria ETS2 ===' -ForegroundColor Cyan
Write-Host 'Procurando o jogo... (abre o ETS2 e entra no caminhao)'
Write-Host ''

# Estado inicial pro painel visual: aguardando o jogo.
Gravar-DadosJs ([ordered]@{
    ts            = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
    ativo         = $false
    pausado       = $false
    frete         = $null
    danoCaminhao  = $null
    reboque       = $null
    recibo        = $null
})

$view = $null
while ($null -eq $view) {
    $view = Abrir-Memoria
    if ($null -eq $view) { Start-Sleep -Seconds 2 }
}

Write-Host 'Conectado! Lendo dados do caminhao...' -ForegroundColor Green
Write-Host 'Para sair: Ctrl + C'
Write-Host ''

# Amostras (tempo, combustivel, odometro) para o consumo instantaneo
$amostras = New-Object System.Collections.ArrayList

# Estado do frete atual (para acompanhar o diesel gasto no frete)
$freteChave      = $null  # identificacao do frete (carga+origem+destino+valor+distancia)
$tanqueInicio    = 0.0    # nivel do tanque quando o frete foi detectado
$odoInicio       = 0.0    # odometro quando o frete foi detectado
$tempoJogoInicio = 0      # relogio do jogo (min) quando o frete foi detectado
$abastecidos     = 0.0    # litros abastecidos no meio do frete
$fuelAnterior    = $null  # nivel do tanque na leitura anterior

# Pedagios do frete atual (canal real do plugin: valor do ultimo
# pedagio em GamePlay.TollgateEvent.PayAmount + sinal Tollgate que
# muda de estado a cada evento - ver offsets). Acumula durante o
# frete e zera a cada frete novo.
$pedagioTotal       = 0.0
$pedagioQtd         = 0
$ultimoSinalPedagio = $null  # ultimo estado lido do sinal Tollgate
$ultimoValorPedagio = 0.0    # ultimo valor de pedagio ja somado

# Sinais de fim de frete vistos durante o frete atual
$entregaVista = $false  # sinal JobDelivered apareceu
$cancelVista  = $false  # sinal JobCancelled apareceu

# Recibo do ultimo frete encerrado: a ultima nota calculada fica
# guardada aqui e, na transicao frete ativo -> sem frete, vira o
# recibo (que tambem e salvo em .txt na pasta recibos).
$freteAtivoAntes = $false  # na leitura anterior havia frete ativo?
$notaSnapshot    = $null   # ultima nota completa calculada
$ciclosFrete     = 0       # leituras seguidas com o frete atual
$ultimoRecibo    = $null   # recibo pronto pro painel visual

while ($true) {
    try {
        $ativo   = $view.ReadBoolean($OFF_SDK_ACTIVE)
        $pausado = $view.ReadBoolean($OFF_PAUSED)
        $marcha  = $view.ReadInt32($OFF_GEAR)
        $velMs   = $view.ReadSingle($OFF_SPEED)
        $rpm     = $view.ReadSingle($OFF_RPM)
        $cruise  = $view.ReadSingle($OFF_CRUISE)
        $fuel    = $view.ReadSingle($OFF_FUEL)
        $fuelAvg = $view.ReadSingle($OFF_FUEL_AVG)
        $odo     = $view.ReadSingle($OFF_ODOMETER)

        # Dados do frete (NOTA DO FRETE)
        $gameTime     = $view.ReadUInt32($OFF_GAME_TIME)
        $deliveryTime = $view.ReadUInt32($OFF_DELIVERY_TIME)
        $plannedDist  = $view.ReadUInt32($OFF_PLANNED_DIST)
        $cargoMass    = $view.ReadSingle($OFF_CARGO_MASS)
        $dmgEngine    = $view.ReadSingle($OFF_DMG_ENGINE)
        $dmgTrans     = $view.ReadSingle($OFF_DMG_TRANSMISSION)
        $dmgCabin     = $view.ReadSingle($OFF_DMG_CABIN)
        $dmgChassis   = $view.ReadSingle($OFF_DMG_CHASSIS)
        $dmgWheels    = $view.ReadSingle($OFF_DMG_WHEELS)
        $navDist      = $view.ReadSingle($OFF_NAV_DISTANCE)
        $navTime      = $view.ReadSingle($OFF_NAV_TIME)
        $cargoDamage  = $view.ReadSingle($OFF_CARGO_DAMAGE)
        $cargoLoaded  = $view.ReadBoolean($OFF_CARGO_LOADED)
        $rendaBruta   = $view.ReadUInt64($OFF_JOB_INCOME)
        $cargoId        = Ler-Texto $view $OFF_CARGO_ID
        $cargoNome      = Ler-Texto $view $OFF_CARGO_NAME
        $cidadeDestId   = Ler-Texto $view $OFF_CITY_DEST_ID
        $cidadeDest     = Ler-Texto $view $OFF_CITY_DEST
        $empresaDest    = Ler-Texto $view $OFF_COMPANY_DEST
        $cidadeOrigemId = Ler-Texto $view $OFF_CITY_SOURCE_ID
        $cidadeOrigem   = Ler-Texto $view $OFF_CITY_SOURCE
        $empresaOrigem  = Ler-Texto $view $OFF_COMPANY_SOURCE

        # Pedagio, eventos de fim de frete e reboque
        $tollPay          = $view.ReadInt64($OFF_TOLLGATE_PAY)
        $evTollgate       = $view.ReadBoolean($OFF_EV_TOLLGATE)
        $evJobDelivered   = $view.ReadBoolean($OFF_EV_JOB_DELIVERED)
        $evJobCancelled   = $view.ReadBoolean($OFF_EV_JOB_CANCELLED)
        $deliveredRevenue = $view.ReadInt64($OFF_DELIVERED_REVENUE)
        $trailerAttached  = $view.ReadBoolean($OFF_TRAILER_ATTACHED)
        $trailerCargoDmg  = $view.ReadSingle($OFF_TRAILER_CARGO_DMG)
    } catch {
        Write-Host 'Conexao com o jogo caiu. Tentando de novo...' -ForegroundColor Yellow
        $view = $null
        while ($null -eq $view) {
            $view = Abrir-Memoria
            if ($null -eq $view) { Start-Sleep -Seconds 2 }
        }
        continue
    }

    $velKmh = [math]::Round($velMs * 3.6)

    # Consumo instantaneo: litros gastos x distancia nos ultimos ~20 s
    $agora = Get-Date
    [void]$amostras.Add(@($agora, $fuel, $odo))
    while ($amostras.Count -gt 2 -and ($agora - $amostras[0][0]).TotalSeconds -gt 20) {
        $amostras.RemoveAt(0)
    }
    $consumoInst = $null
    if ($amostras.Count -ge 2) {
        $ref = $amostras[0]
        $distKm = $odo - $ref[2]
        $gastoL = $ref[1] - $fuel
        if ($gastoL -lt 0) {
            # abasteceu: recomeca a medicao
            $amostras.Clear()
            [void]$amostras.Add(@($agora, $fuel, $odo))
        } elseif ($distKm -ge 0.05 -and $gastoL -gt 0) {
            $consumoInst = $distKm / $gastoL
        }
    }

    if ($marcha -eq 0) { $marchaTxt = 'N' }
    elseif ($marcha -lt 0) { $marchaTxt = 'R' }
    else { $marchaTxt = "$marcha" }

    $odoTxt = $odo.ToString('N1', [System.Globalization.CultureInfo]'pt-BR')

    # Dados do frete pro painel visual (preenchidos mais abaixo,
    # quando as contas da nota sao feitas; $null = sem frete)
    $freteDados = $null

    # --------------------------------------------------------
    # Acompanhamento do frete atual
    # --------------------------------------------------------
    $temFrete = ($rendaBruta -gt 0) -or ($cargoNome -ne '')
    $renda = [double]$rendaBruta
    if ($temFrete) {
        $chave = '{0}|{1}|{2}|{3}|{4}' -f $cargoId, $cidadeOrigemId, $cidadeDestId, $rendaBruta, $plannedDist
        if ($chave -ne $freteChave) {
            # Frete novo detectado: zera os contadores do frete
            $freteChave      = $chave
            $tanqueInicio    = $fuel
            $odoInicio       = $odo
            $tempoJogoInicio = $gameTime
            $abastecidos     = 0.0
            $fuelAnterior    = $fuel
            $pedagioTotal       = 0.0
            $pedagioQtd         = 0
            $ultimoSinalPedagio = $null
            $ultimoValorPedagio = 0.0
            $entregaVista = $false
            $cancelVista  = $false
            $ciclosFrete  = 0
        } elseif ($null -ne $fuelAnterior) {
            # Salto positivo no tanque = abastecimento no meio do frete
            $salto = $fuel - $fuelAnterior
            if ($salto -gt 1.0) { $abastecidos += $salto }
            $fuelAnterior = $fuel
        }

        # Pedagio novo? O sinal Tollgate muda de estado a cada
        # evento e o valor pago fica em TollgateEvent.PayAmount.
        # Soma quando o sinal alterna OU quando o valor muda com o
        # sinal ativo (uma vez por evento detectado). Limitacao:
        # dois pedagios seguidos de MESMO valor, sem o sinal
        # alternar entre duas leituras (~0,3 s), podem contar 1 so.
        $valorPedagio = [double]$tollPay
        if ($valorPedagio -gt 0) {
            $mudouSinal = ($null -ne $ultimoSinalPedagio) -and ($evTollgate -ne $ultimoSinalPedagio)
            $mudouValor = ($valorPedagio -ne $ultimoValorPedagio)
            if ($mudouSinal -or ($evTollgate -and $mudouValor)) {
                $pedagioTotal += $valorPedagio
                $pedagioQtd++
                $ultimoValorPedagio = $valorPedagio
            }
        }
        $ultimoSinalPedagio = $evTollgate

        # Sinais de fim de frete (ficam lembrados ate o frete sumir)
        if ($evJobDelivered) { $entregaVista = $true }
        if ($evJobCancelled) { $cancelVista = $true }

        $ciclosFrete++
        $freteAtivoAntes = $true
    } else {
        # Transicao frete ativo -> sem frete = frete encerrado.
        # Criterio: os campos do trabalho (valor/carga) zeraram
        # depois de um frete confirmado (valor > 0, carga nomeada,
        # visto em 2+ leituras). A ultima nota calculada vira o
        # RECIBO: ENTREGUE se o sinal de entrega (ou a receita da
        # entrega) apareceu; senao, ENCERRADO.
        if ($freteAtivoAntes -and $null -ne $notaSnapshot -and $ciclosFrete -ge 2 -and
            [double]$notaSnapshot.bruto -gt 0 -and [string]$notaSnapshot.carga -ne '') {
            if ($cancelVista -and -not $entregaVista) { $statusRecibo = 'ENCERRADO' }
            elseif ($entregaVista -or $deliveredRevenue -gt 0) { $statusRecibo = 'ENTREGUE' }
            else { $statusRecibo = 'ENCERRADO' }
            $rec = [ordered]@{}
            foreach ($k in @('carga','pesoT','origemEmpresa','origemCidade','destinoEmpresa','destinoCidade',
                             'distTotalKm','distRodadaKm','distRestanteKm','tempoFreteMin','bruto','danoCarga',
                             'descontoDano','litrosDiesel','precoDiesel','custoDiesel','pedagiosTotal','pedagiosQtd',
                             'lucro','lucroKm','lucroHora')) {
                $rec[$k] = $notaSnapshot[$k]
            }
            $rec['progresso'] = $(if ($statusRecibo -eq 'ENTREGUE') { 1.0 } else { [double]$notaSnapshot.progresso })
            $rec['prazoRestanteMin'] = $null
            $rec['tempoRotaMin'] = $null
            $rec['riscoAtraso'] = $false
            $rec['prazoVencido'] = $false
            $rec['carregada'] = $true
            $rec['status'] = $statusRecibo
            $rec['fimHora'] = Get-Date -Format 'dd/MM HH:mm'
            $ultimoRecibo = $rec
            Salvar-ReciboTxt $rec
        }
        $freteAtivoAntes = $false
        $notaSnapshot    = $null
        $ciclosFrete     = 0
        $freteChave   = $null
        $fuelAnterior = $fuel
    }

    Clear-Host
    Write-Host '=== Telemetria ETS2 ===' -ForegroundColor Cyan
    if (-not $ativo) {
        Write-Host 'Aguardando entrar no caminhao...' -ForegroundColor Yellow
        Gravar-DadosJs ([ordered]@{
            ts            = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
            ativo         = $false
            pausado       = [bool]$pausado
            frete         = $null
            danoCaminhao  = $null
            reboque       = $null
            recibo        = $ultimoRecibo
        })
    } else {
        Write-Host ''
        Write-Host ("  Velocidade : {0} km/h" -f $velKmh) -ForegroundColor White
        Write-Host ("  Odometro   : {0} km" -f $odoTxt) -ForegroundColor White
        Write-Host ("  Marcha     : {0}" -f $marchaTxt)
        Write-Host ("  RPM        : {0}" -f [math]::Round($rpm))
        Write-Host ("  Combustivel: {0} L" -f [math]::Round($fuel))
        if ($null -ne $consumoInst) {
            Write-Host ("  Consumo inst.: {0} km/L" -f $consumoInst.ToString('N1', [System.Globalization.CultureInfo]'pt-BR'))
        } else {
            Write-Host '  Consumo inst.: -- (andando ele aparece)'
        }
        if ($fuelAvg -gt 0) {
            $fuelAvgKmL = 1 / $fuelAvg
            Write-Host ("  Consumo medio: {0} km/L" -f $fuelAvgKmL.ToString('N1', [System.Globalization.CultureInfo]'pt-BR'))
        }
        if ($cruise -gt 0) {
            Write-Host ("  Piloto aut.: {0} km/h" -f [math]::Round($cruise * 3.6))
        }

        # ----------------------------------------------------
        # Dano do caminhao e reparo estimado: calculado SEMPRE
        # (com ou sem frete) - o bloco de dano nao depende da
        # nota. As contas sao as mesmas de antes, so mudaram de
        # lugar. O reparo e so informacao, fora do lucro.
        # ----------------------------------------------------
        $dmgMotorF  = Limita $dmgEngine 0 1
        $dmgTransF  = Limita $dmgTrans 0 1
        $dmgCabF    = Limita $dmgCabin 0 1
        $dmgChassiF = Limita $dmgChassis 0 1
        $dmgRodasF  = Limita $dmgWheels 0 1
        $repMotor  = $dmgMotorF * $REPARO_MOTOR
        $repTrans  = $dmgTransF * $REPARO_TRANSMISSAO
        $repCab    = $dmgCabF * $REPARO_CABINE
        $repChassi = $dmgChassiF * $REPARO_CHASSI
        $repRodas  = $dmgRodasF * $REPARO_RODAS
        $repTotal  = $repMotor + $repTrans + $repCab + $repChassi + $repRodas
        $danoPartes = [ordered]@{
            motor       = [ordered]@{ pct = [double]$dmgMotorF;  reparo = [double]$repMotor }
            transmissao = [ordered]@{ pct = [double]$dmgTransF;  reparo = [double]$repTrans }
            cabine      = [ordered]@{ pct = [double]$dmgCabF;    reparo = [double]$repCab }
            chassi      = [ordered]@{ pct = [double]$dmgChassiF; reparo = [double]$repChassi }
            rodas       = [ordered]@{ pct = [double]$dmgRodasF;  reparo = [double]$repRodas }
        }
        $danoCaminhaoDados = [ordered]@{
            motor       = $danoPartes.motor
            transmissao = $danoPartes.transmissao
            cabine      = $danoPartes.cabine
            chassi      = $danoPartes.chassi
            rodas       = $danoPartes.rodas
            reparoTotal = [double]$repTotal
        }

        # ----------------------------------------------------
        # NOTA DO FRETE
        # ----------------------------------------------------
        Write-Host ''
        Write-Host '--- NOTA DO FRETE ---' -ForegroundColor Yellow
        if (-not $temFrete) {
            Write-Host '  Sem frete ativo. Aceite um frete que a nota aparece aqui.'
        } else {
            # Contas do frete
            $litrosFrete = ($tanqueInicio - $fuel) + $abastecidos
            if ($litrosFrete -lt 0) { $litrosFrete = 0 }
            $custoDiesel  = $litrosFrete * $PRECO_DIESEL
            $danoFrac     = Limita $cargoDamage 0 1
            $descontoDano = $renda * $danoFrac
            $lucro        = $renda - $descontoDano - $custoDiesel - $pedagioTotal

            $distRodada = $odo - $odoInicio
            if ($distRodada -lt 0) { $distRodada = 0 }
            # Distancia restante: canal de navegacao do plugin (metros).
            # Se nao houver rota no GPS, deriva de planejada - rodada.
            if ($navDist -gt 0) {
                $distRestante = $navDist / 1000.0
            } elseif ($plannedDist -gt $distRodada) {
                $distRestante = $plannedDist - $distRodada
            } else {
                $distRestante = 0
            }
            if ($plannedDist -gt 0) { $distTotal = [double]$plannedDist }
            else { $distTotal = $distRodada + $distRestante }

            # Tempo decorrido no frete pelo RELOGIO DO JOGO (minutos)
            $tempoFreteMin = [int64]$gameTime - [int64]$tempoJogoInicio
            if ($tempoFreteMin -lt 0) { $tempoFreteMin = 0 }

            $lucroKm   = $null
            if ($distTotal -gt 0) { $lucroKm = $lucro / $distTotal }
            $lucroHora = $null
            if ($tempoFreteMin -gt 0) { $lucroHora = $lucro / ($tempoFreteMin / 60.0) }

            # Prazo de entrega e risco de atraso
            $prazoRestante = $null
            if ($deliveryTime -gt 0) { $prazoRestante = [int64]$deliveryTime - [int64]$gameTime }
            $riscoAtraso = $false
            if ($tempoFreteMin -ge 5 -and $distRodada -ge 1 -and $null -ne $prazoRestante) {
                $velMediaFrete = $distRodada / $tempoFreteMin   # km por minuto do jogo
                if ($velMediaFrete -gt 0) {
                    $etaMin = $distRestante / $velMediaFrete
                    if ($etaMin -gt $prazoRestante) { $riscoAtraso = $true }
                }
            }

            # (O reparo estimado por parte foi calculado acima,
            # fora da nota - o bloco de dano agora e independente.)

            # Monta o bloco do frete pro painel visual (dados.js).
            # Sao os mesmos numeros mostrados no console - nada muda
            # nas contas, e so uma copia pra pagina desenhar.
            $tempoRotaMin = $null
            if ($navTime -gt 0) { $tempoRotaMin = [double]($navTime / 60.0) }
            $progresso = 0.0
            if ($distTotal -gt 0) { $progresso = Limita ($distRodada / $distTotal) 0 1 }
            $freteDados = [ordered]@{
                carga           = $cargoNome
                pesoT           = [double]($cargoMass / 1000.0)
                carregada       = [bool]$cargoLoaded
                origemEmpresa   = $empresaOrigem
                origemCidade    = $cidadeOrigem
                destinoEmpresa  = $empresaDest
                destinoCidade   = $cidadeDest
                distTotalKm     = [double]$distTotal
                distRodadaKm    = [double]$distRodada
                distRestanteKm  = [double]$distRestante
                progresso       = [double]$progresso
                prazoRestanteMin = $prazoRestante
                prazoVencido    = ($null -ne $prazoRestante -and $prazoRestante -lt 0)
                tempoFreteMin   = [double]$tempoFreteMin
                tempoRotaMin    = $tempoRotaMin
                riscoAtraso     = [bool]$riscoAtraso
                bruto           = [double]$renda
                danoCarga       = [double]$danoFrac
                descontoDano    = [double]$descontoDano
                litrosDiesel    = [double]$litrosFrete
                precoDiesel     = [double]$PRECO_DIESEL
                custoDiesel     = [double]$custoDiesel
                lucro           = [double]$lucro
                lucroKm         = $lucroKm
                lucroHora       = $lucroHora
                reparoTotal     = [double]$repTotal
                pedagiosTotal   = [double]$pedagioTotal
                pedagiosQtd     = [int]$pedagioQtd
                dano            = $danoPartes
            }
            # Guarda a nota como snapshot: se o frete sumir numa
            # das proximas leituras, ela vira o recibo final.
            $notaSnapshot = $freteDados

            $pesoTxt = ($cargoMass / 1000.0).ToString('N1', $PTBR)
            Write-Host ("  Carga : {0} ({1} t)" -f $cargoNome, $pesoTxt) -ForegroundColor White
            if (-not $cargoLoaded) {
                Write-Host '          (carga ainda nao carregada - indo buscar)'
            }
            Write-Host ("  De    : {0} ({1})" -f $empresaOrigem, $cidadeOrigem)
            Write-Host ("  Para  : {0} ({1})" -f $empresaDest, $cidadeDest)
            $distTxt = "  Dist. : planejada {0} km | rodada {1} km | faltam {2} km" -f `
                ([math]::Round($distTotal)), ([math]::Round($distRodada)), ([math]::Round($distRestante))
            Write-Host $distTxt
            if ($navTime -gt 0) {
                Write-Host ("          tempo de rota (GPS): {0}" -f (Formata-Duracao ($navTime / 60.0)))
            }
            if ($null -ne $prazoRestante) {
                if ($prazoRestante -ge 0) {
                    Write-Host ("  Prazo : restam {0} (relogio do jogo) | tempo no frete: {1}" -f `
                        (Formata-Duracao $prazoRestante), (Formata-Duracao $tempoFreteMin))
                } else {
                    Write-Host ("  Prazo : VENCIDO ha {0} (relogio do jogo)" -f (Formata-Duracao (-$prazoRestante))) -ForegroundColor Red
                }
            }
            if ($riscoAtraso) {
                Write-Host '  *** RISCO DE ATRASO no ritmo atual! ***' -ForegroundColor Red
            }
            Write-Host '  ----------------------------------------'
            Write-Host ("  Frete bruto .........: {0}" -f (Moeda $renda))
            Write-Host ("  Dano na carga {0} ...: - {1}" -f (Pct $danoFrac), (Moeda $descontoDano))
            Write-Host ("  Diesel {0} L x {1}/L : - {2}" -f `
                $litrosFrete.ToString('N1', $PTBR), (Moeda2 $PRECO_DIESEL), (Moeda $custoDiesel))
            if ($pedagioQtd -gt 0) {
                Write-Host ("  Pedagios ({0}) ........: - {1}" -f $pedagioQtd, (Moeda $pedagioTotal))
            }
            if ($lucro -ge 0) {
                Write-Host ("  LUCRO ESTIMADO ......: {0}" -f (Moeda $lucro)) -ForegroundColor Green
            } else {
                Write-Host ("  LUCRO ESTIMADO ......: {0}" -f (Moeda $lucro)) -ForegroundColor Red
            }
            $rentab = '  Rentabilidade .......: '
            if ($null -ne $lucroKm)   { $rentab += ("{0}/km" -f (Moeda2 $lucroKm)) } else { $rentab += '--/km' }
            $rentab += ' | '
            if ($null -ne $lucroHora) { $rentab += ("{0}/hora (jogo)" -f (Moeda2 $lucroHora)) } else { $rentab += '--/hora' }
            Write-Host $rentab
        }

        # ----------------------------------------------------
        # DANO DO CAMINHAO - aparece SEMPRE (com ou sem frete).
        # A linha da carga segue a regra: com frete, dano do
        # frete; sem frete mas com reboque acoplado, dano da
        # carga do reboque; sem nenhum dos dois, sem linha.
        # ----------------------------------------------------
        Write-Host ''
        Write-Host '--- Dano do caminhao (reparo estimado) ---' -ForegroundColor Yellow
        Write-Host ("  Motor {0}: {1} | Transmissao {2}: {3}" -f `
            (Pct $dmgMotorF), (Moeda $repMotor), (Pct $dmgTransF), (Moeda $repTrans))
        Write-Host ("  Cabine {0}: {1} | Chassi {2}: {3} | Rodas {4}: {5}" -f `
            (Pct $dmgCabF), (Moeda $repCab), (Pct $dmgChassiF), (Moeda $repChassi), `
            (Pct $dmgRodasF), (Moeda $repRodas))
        Write-Host ("  Se consertar agora: - {0} (NAO descontado do lucro)" -f (Moeda $repTotal)) -ForegroundColor DarkYellow
        if ($temFrete) {
            Write-Host ("  Carga {0} (dano do frete atual)" -f (Pct (Limita $cargoDamage 0 1)))
        } elseif ($trailerAttached) {
            Write-Host ("  Carga {0} (reboque acoplado, sem frete)" -f (Pct (Limita $trailerCargoDmg 0 1)))
        }
        if ($null -ne $ultimoRecibo -and -not $temFrete) {
            Write-Host ''
            Write-Host ("  Ultimo frete {0}: lucro final de {1} (recibo salvo na pasta recibos)" -f `
                $ultimoRecibo.status, (Moeda ([double]$ultimoRecibo.lucro))) -ForegroundColor DarkGray
        }

        if ($pausado) {
            Write-Host ''
            Write-Host '  (jogo pausado)' -ForegroundColor Yellow
        }

        # Grava o estado completo pro painel visual (dados.js)
        $dadosPainel = [ordered]@{
            ts              = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
            ativo           = $true
            pausado         = [bool]$pausado
            velKmh          = [double]$velKmh
            rpm             = [double][math]::Round($rpm)
            marcha          = $marchaTxt
            cruiseKmh       = [double][math]::Round($cruise * 3.6)
            combustivel     = [double]$fuel
            odometro        = [double]$odo
            consumoMedioKmL = $null
            consumoInstKmL  = $null
            frete           = $freteDados
            danoCaminhao    = $danoCaminhaoDados
            reboque         = [ordered]@{
                acoplado  = [bool]$trailerAttached
                danoCarga = [double](Limita $trailerCargoDmg 0 1)
            }
            recibo          = $(if ($temFrete) { $null } else { $ultimoRecibo })
        }
        if ($fuelAvg -gt 0) { $dadosPainel.consumoMedioKmL = [double](1 / $fuelAvg) }
        if ($null -ne $consumoInst) { $dadosPainel.consumoInstKmL = [double]$consumoInst }
        Gravar-DadosJs $dadosPainel
    }
    Start-Sleep -Milliseconds 300
}
