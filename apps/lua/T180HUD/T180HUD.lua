-- T180 HUD: app Lua para Assetto Corsa com Custom Shaders Patch (CSP).
-- Três janelas (tempo, voltas, velocímetro) desenhadas por código; as cores ficam em ac.storage.
-- Core e frame são lidos dos canais 21 e 22 do script de física do T-180, em Kelvin.

local FONT_ASCENT = 0.95
local KMH_TO_MPH = 0.621371
local CORE_CHANNEL, FRAME_CHANNEL = 21, 22
local TEMP_MIN = 273.15

-- Faixas usadas pelo próprio mod: branco até `cool`, vermelho a partir de `hot`, transição entre os dois.
local CORE_RANGE = { max = 1800, cool = 1000, hot = 1800 }
local FRAME_RANGE = { max = 1000, cool = 600, hot = 850 }

-- Largura de cada caractere (em milésimos do tamanho): fonte larga, usada no painel de tempo,
-- e fonte de segmentos, usada em voltas e velocímetro.
local WIDE_W = {
  [' '] = 411, ['!'] = 352, ['"'] = 505, ['#'] = 970, ['$'] = 875, ['%'] = 1251, ['&'] = 1208, ['\''] = 282,
  ['('] = 466, [')'] = 466, ['*'] = 626, ['+'] = 778, [','] = 334, ['-'] = 620, ['.'] = 331, ['/'] = 700,
  ['0'] = 1180, ['1'] = 440, ['2'] = 1180, ['3'] = 1180, ['4'] = 1180, ['5'] = 1180, ['6'] = 1180, ['7'] = 1180,
  ['8'] = 1180, ['9'] = 1180, [':'] = 370, [';'] = 334, ['<'] = 889, ['='] = 778, ['>'] = 889, ['?'] = 840,
  ['@'] = 1390, ['A'] = 1150, ['B'] = 1092, ['C'] = 1000, ['D'] = 1080, ['E'] = 1007, ['F'] = 984, ['G'] = 1058,
  ['H'] = 1054, ['I'] = 274, ['J'] = 900, ['K'] = 1082, ['L'] = 888, ['M'] = 1184, ['N'] = 1059, ['O'] = 1256,
  ['P'] = 1065, ['Q'] = 1256, ['R'] = 1068, ['S'] = 1076, ['T'] = 1120, ['U'] = 1055, ['V'] = 1150, ['W'] = 1259,
  ['X'] = 1190, ['Y'] = 1200, ['Z'] = 989, ['['] = 414, ['\\'] = 715, [']'] = 414, ['^'] = 824, ['_'] = 818,
  ['`'] = 560, ['a'] = 904, ['b'] = 854, ['c'] = 825, ['d'] = 854, ['e'] = 926, ['f'] = 716, ['g'] = 848,
  ['h'] = 812, ['i'] = 259, ['j'] = 259, ['k'] = 890, ['l'] = 256, ['m'] = 1069, ['n'] = 812, ['o'] = 971,
  ['p'] = 854, ['q'] = 854, ['r'] = 747, ['s'] = 891, ['t'] = 716, ['u'] = 812, ['v'] = 913, ['w'] = 1047,
  ['x'] = 954, ['y'] = 818, ['z'] = 812, ['{'] = 532, ['|'] = 305, ['}'] = 532, ['~'] = 778,
}
local DIGITAL_W = {
  [' '] = 352, ['!'] = 246, ['"'] = 438, ['#'] = 891, ['$'] = 881, ['%'] = 1080, ['&'] = 1049, ['\''] = 276,
  ['('] = 325, [')'] = 329, ['*'] = 572, ['+'] = 505, [','] = 264, ['-'] = 540, ['.'] = 257, ['/'] = 580,
  ['0'] = 931, ['1'] = 241, ['2'] = 931, ['3'] = 931, ['4'] = 931, ['5'] = 931, ['6'] = 931, ['7'] = 931,
  ['8'] = 931, ['9'] = 931, [':'] = 230, [';'] = 285, ['<'] = 529, ['='] = 713, ['>'] = 531, ['?'] = 758,
  ['@'] = 915, ['A'] = 935, ['B'] = 930, ['C'] = 919, ['D'] = 932, ['E'] = 856, ['F'] = 808, ['G'] = 928,
  ['H'] = 951, ['I'] = 239, ['J'] = 872, ['K'] = 891, ['L'] = 871, ['M'] = 1038, ['N'] = 930, ['O'] = 926,
  ['P'] = 884, ['Q'] = 988, ['R'] = 922, ['S'] = 925, ['T'] = 849, ['U'] = 926, ['V'] = 1121, ['W'] = 1318,
  ['X'] = 908, ['Y'] = 901, ['Z'] = 918, ['['] = 307, ['\\'] = 581, [']'] = 309, ['_'] = 926, ['`'] = 311,
  ['a'] = 776, ['b'] = 746, ['c'] = 777, ['d'] = 746, ['e'] = 774, ['f'] = 486, ['g'] = 764, ['h'] = 747,
  ['i'] = 253, ['j'] = 267, ['k'] = 722, ['l'] = 371, ['m'] = 1093, ['n'] = 778, ['o'] = 774, ['p'] = 742,
  ['q'] = 742, ['r'] = 586, ['s'] = 767, ['t'] = 498, ['u'] = 777, ['v'] = 883, ['w'] = 1181, ['x'] = 774,
  ['y'] = 766, ['z'] = 780, ['{'] = 4000, ['|'] = 377, ['}'] = 4000, ['~'] = 452,
}

local WIDE = { face = ui.DWriteFont('fonts/T180HUD-Wide.ttf'), widths = WIDE_W }
local WIDE_SLANTED = { face = ui.DWriteFont('fonts/T180HUD-WideSlanted.ttf'), widths = WIDE_W }
local DIGITAL = { face = ui.DWriteFont('fonts/T180HUD-Digital.ttf'), widths = DIGITAL_W }
local DIGITAL_SLANTED = { face = ui.DWriteFont('fonts/T180HUD-DigitalSlanted.ttf'), widths = DIGITAL_W }

---------------------------------------------------------------------------------------------------
-- Configurações
---------------------------------------------------------------------------------------------------

local function hex(v, a)
  return rgbm(math.floor(v / 65536) / 255, math.floor(v / 256) % 256 / 255, v % 256 / 255, a or 1)
end

-- { chave, nome na tela, cor padrão }. As demais cores do HUD são derivadas destas.
local COLORS = {
  { 'main', 'Main', hex(0xD20000) },
  { 'accent', 'Text and highlights', hex(0xFFFFFF) },
  { 'background', 'Background', hex(0x000000) },
  { 'good', 'Best lap', hex(0x00FF00) },
  { 'jack', 'Jumpjack', hex(0x00FF00) },
  { 'boost', 'Boost', hex(0x25C4FF) },
  { 'drift', 'Angle', hex(0xFFD400) },
  { 'throttle', 'Throttle', hex(0x00B800) },
  { 'brake', 'Brake', hex(0xD20000) },
  { 'hot', 'Temperature limit', hex(0xFF0000) },
}

local DEFAULTS = { useMph = false, gearFocus = false, sizeTime = 1, sizeLaps = 1, sizeSpeed = 1 }
-- `ac.storage` passa a usar o próprio objeto recebido como valor atual, então recebe uma cópia;
-- sem isso, a cor original seria sobrescrita e o botão de redefinir não teria efeito.
for _, item in ipairs(COLORS) do DEFAULTS[item[1]] = item[3]:clone() end

local settings = ac.storage(DEFAULTS, 'T180HUD')
local C = {} -- cores prontas para desenhar

local function shade(c, k, a)
  return rgbm(math.min(1, c.r * k), math.min(1, c.g * k), math.min(1, c.b * k), c.mult * (a or 1))
end

local function lerpColor(a, b, t)
  return rgbm(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, a.mult + (b.mult - a.mult) * t)
end

local function reloadColors()
  local main, accent, back = settings.main:clone(), settings.accent:clone(), settings.background:clone()
  local jack, throttle, brake = settings.jack:clone(), settings.throttle:clone(), settings.brake:clone()
  C.timeBorder, C.lapsBorder, C.speedRing, C.speedText, C.speedLabels = main, main, main, main, main
  C.timeLast, C.rpmOff = main, main
  C.speedBorder = shade(main, 1.215)
  C.timeStripes, C.timeMesh = shade(main, 0.315), shade(main, 1, 0.5)
  C.jackOn, C.jackOff, C.jackReady = shade(jack, 0.72), shade(jack, 0.16), jack
  C.throttleOn, C.throttleOff, C.brakeOn, C.brakeOff = throttle, shade(throttle, 0.2), brake, shade(brake, 0.2)
  C.boostOn, C.boostOff = settings.boost:clone(), shade(settings.boost, 0.36)
  C.boostGlow = lerpColor(settings.boost, rgbm(1, 1, 1, 1), 0.55)
  C.driftScale, C.tempOff = main, shade(main, 0.35)
  C.timeCurrent, C.timePos, C.lapsOn, C.lapsText = accent, accent, accent, accent
  C.speedGear, C.rpmOn, C.tempNames = accent, accent, accent
  C.lapsOff = shade(accent, 0.337)
  C.timeBg, C.lapsBg, C.speedBg = back, back, back
  C.timeBest, C.tempCool, C.tempHot = settings.good:clone(), accent, settings.hot:clone()
  C.driftBar, C.driftTrend = settings.drift:clone(), shade(main, 1.215)
end
reloadColors()

---------------------------------------------------------------------------------------------------
-- Desenho: coordenadas de projeto convertidas para a janela
---------------------------------------------------------------------------------------------------

local ox, oy, S = 0, 0, 1
local tmp, tmp2 = vec2(), vec2()
local TAU = math.pi * 2

local function pt(x, y) return tmp:set(ox + x * S, oy + y * S) end
local function px(v) return math.max(1, v * S) end

local function withAlpha(c, k) return rgbm(c.r, c.g, c.b, c.mult * k) end

-- Encaixa a arte (w × h, a partir de x0, y0) no centro da janela.
local function beginPanel(x0, y0, w, h, size)
  local win = ui.windowSize()
  S = math.min(win.x / w, win.y / h) * size
  ox = (win.x - w * S) / 2 - x0 * S
  oy = (win.y - h * S) / 2 - y0 * S
end

-- Ângulos em graus, no sentido horário da tela, com 0 à direita.
local function ellipsePath(cx, cy, rx, ry, from, to, steps)
  for i = 0, steps do
    local a = math.rad(from + (to - from) * i / math.max(1, steps))
    ui.pathLineTo(pt(cx + math.cos(a) * rx, cy + math.sin(a) * ry))
  end
end

local function ellipseFill(cx, cy, rx, ry, color)
  ui.pathClear()
  ellipsePath(cx, cy, rx, ry, 0, 360 * 95 / 96, 95)
  ui.pathFillConvex(color)
end

local function ellipseStroke(cx, cy, rx, ry, color, thickness)
  ui.pathClear()
  ellipsePath(cx, cy, rx, ry, 0, 360 * 95 / 96, 95)
  ui.pathStroke(color, true, px(thickness))
end

local function polygon(points, color)
  ui.pathClear()
  for i = 1, #points, 2 do ui.pathLineTo(pt(points[i], points[i + 1])) end
  ui.pathFillConvex(color)
end

local function line(x1, y1, x2, y2, color, thickness)
  tmp:set(ox + x1 * S, oy + y1 * S)
  tmp2:set(ox + x2 * S, oy + y2 * S)
  ui.drawLine(tmp, tmp2, color, px(thickness))
end

-- Traços radiais: os `lit` primeiros usam `on`, os demais `off`; o da ponta acende aos poucos.
local function tickRing(cx, cy, rxIn, ryIn, rxOut, ryOut, count, startDeg, stepDeg, lit, on, off, thickness)
  for i = 0, count - 1 do
    local a = math.rad(startDeg + stepDeg * i)
    local c, s = math.cos(a), math.sin(a)
    local k = math.max(0, math.min(1, lit - i))
    local color = k == 1 and on or k == 0 and off or lerpColor(off, on, k)
    line(cx + c * rxIn, cy + s * ryIn, cx + c * rxOut, cy + s * ryOut, color, thickness)
  end
end

local function charWidth(font, ch) return font.widths[ch] or 700 end

-- `mono`: todos os algarismos ocupam a mesma largura, para o texto não tremer.
local function textWidth(font, str, size, mono)
  local w = 0
  for i = 1, #str do
    local ch = str:sub(i, i)
    w = w + ((mono and ch:find('%d')) and font.widths['0'] or charWidth(font, ch))
  end
  return w * size / 1000
end

-- `y` é a linha de base; `align` vai de 0 (esquerda) a 1 (direita). Retorna a posição final em x.
local function text(font, str, size, x, y, color, align, mono)
  local width = textWidth(font, str, size, mono)
  x = x - width * (align or 0)
  local top = y - FONT_ASCENT * size
  ui.pushDWriteFont(font.face)
  if mono then
    local cx = x
    for i = 1, #str do
      local ch = str:sub(i, i)
      local cell = ch:find('%d') and font.widths['0'] or charWidth(font, ch)
      ui.dwriteDrawText(ch, size * S, pt(cx + (cell - charWidth(font, ch)) * size / 2000, top), color)
      cx = cx + cell * size / 1000
    end
  else
    ui.dwriteDrawText(str, size * S, pt(x, top), color)
  end
  ui.popDWriteFont()
  return x + width
end

local function fitSize(font, str, size, maxWidth)
  return size * math.min(1, maxWidth / textWidth(font, str, size))
end

---------------------------------------------------------------------------------------------------
-- Dados do jogo
---------------------------------------------------------------------------------------------------

local physics

local function finite(v) return type(v) == 'number' and v == v and math.abs(v) < 1e9 end

-- Retorna nil quando o carro não informa a temperatura (ou durante o replay).
local function readTemp(channel)
  if ac.isInReplayMode() then return nil end
  local ok, value = pcall(function()
    physics = physics or ac.getCarPhysics(0)
    return physics.scriptControllerInputs[channel]
  end)
  if ok and finite(value) and value > 1 then return value end
  return nil
end

-- Carga dos jumpjacks (0 a 1 em cada canto), publicada pelo script de física do mod.
-- O layout precisa ser idêntico ao do mod, na mesma ordem, senão o jogo cria outro canal.
local telemetryOk, telemetry = pcall(function()
  local fields = { ac.StructItem.key(ac.getCarID(0) .. '_t180_telem_0') }
  for _, name in ipairs {
    'turbineRPM', 'turbineThrottle', 'turbineAfterburner', 'turbineFuelPump', 'turbineThermalDerate',
    'turbineCoreThrust', 'turbineAfterburnerThrust', 'systemTotalThrust', 'driftAngle', 'syntheticDownforce',
    'controlPedal', 'jackChargeFL', 'jackChargeFR', 'jackChargeRL', 'jackChargeRR',
    'jackForceFL', 'jackForceFR', 'jackForceRL', 'jackForceRR',
    'jackPosFL', 'jackPosFR', 'jackPosRL', 'jackPosRR',
  } do fields[name] = ac.StructItem.float() end
  return ac.connect(fields, true, ac.SharedNamespace.Shared)
end)

local jackButtons = {}
pcall(function()
  for _, name in ipairs { 'A', 'JUMPJACK_LEFT', 'JUMPJACK_RIGHT', 'JUMPJACK_FRONT', 'JUMPJACK_REAR' } do
    table.insert(jackButtons, ac.ControlButton('__EXT_LIGHT_' .. name))
  end
end)

local jackSeen, jackEstimate = false, 0

-- Carga do canto mais carregado, já que o piloto pode acionar só um lado.
local function jackCharge(car, dt)
  if ac.isInReplayMode() then return 0 end
  local charge = 0
  if telemetryOk then
    for _, corner in ipairs { 'FL', 'FR', 'RL', 'RR' } do
      local value = telemetry['jackCharge' .. corner]
      if finite(value) then charge = math.max(charge, value) end
    end
  end
  if charge > 0.001 then jackSeen = true end
  if jackSeen then return math.min(1, charge) end

  -- Carro sem esse canal: estimativa pelo botão, com o mesmo tempo usado no app Specometer (2 s)
  local held = car.extraA
  for _, button in ipairs(jackButtons) do held = held or button:down() end
  jackEstimate = held and math.min(1, jackEstimate + dt * 0.5) or math.max(0, jackEstimate - dt * 10)
  return jackEstimate
end

local function tempColor(value, range)
  if value <= range.cool then return C.tempCool end
  if value < range.hot then return lerpColor(C.tempCool, C.tempHot, (value - range.cool) / (range.hot - range.cool)) end
  return C.tempHot
end

local function splitTime(ms)
  ms = math.floor(ms)
  return string.format('%d:%02d', math.floor(ms / 60000), math.floor(ms / 1000) % 60), string.format(':%03d', ms % 1000)
end

local function lapTime(ms)
  if not finite(ms) or ms <= 0 then return '-:--:---' end
  local a, b = splitTime(ms)
  return a .. b
end

local function totalLaps(sim)
  local ok, laps = pcall(function() return ac.getSession(sim.currentSessionIndex).laps end)
  return ok and finite(laps) and laps > 0 and laps or 0
end

-- Progresso da volta (0 a 1), usado pelo anel do painel de voltas.
--  1. Posição na linha da pista, se a pista tiver uma que cubra a volta toda.
--  2. Distância percorrida dividida pelo comprimento da volta. O comprimento é medido a cada volta
--     completa e fica salvo por pista; antes disso vale o informado pela pista.
local lapProgress = 0
local prevLapTime, prevLapCount
local lapDistance, lapComplete = 0, false -- metros; se a volta atual começou na linha de chegada
local lineOk, lineOffset, lineSeen = true, 0, false
local lineMin, lineMax = 2, -1
local ended, endedAge = nil, 0 -- resumo da volta que acabou de terminar

-- Depois de voltar aos boxes ou reiniciar a sessão, o anel e o relógio recomeçam do zero:
-- o anel mede o caminho entre esse ponto e a chegada, e o relógio conta a partir desse momento.
local ringBase, clockBase = 0, 0
local relocated = false -- o reinício veio de uma mudança de lugar, e não só do relógio
local settling = 0 -- quadros em que a nova posição do carro ainda pode estar mudando
local prevPos

local function finiteDistance(a, b) return finite(a.x) and finite(b.x) and (a - b):length() or 0 end

local function trackName()
  local ok, id = pcall(function() return ac.getTrackFullID('_') end)
  return ok and tostring(id) or 'pista'
end
local savedLength = ac.storage('T180HUD_volta_' .. trackName(), 0)

-- Comprimento escrito na ficha da pista, como "5.2 km" ou "5200 m".
local function lengthFromTrackInfo()
  local ok, meters = pcall(function()
    local layout = ac.getTrackLayout()
    local file = ac.getFolder(ac.FolderID.ContentTracks) .. '/' .. ac.getTrackID() .. '/ui/'
      .. (layout and layout ~= '' and layout .. '/' or '') .. 'ui_track.json'
    local str = (io.load(file) or ''):match('"length"%s*:%s*"?([^",}]+)')
    local value = tonumber((str:gsub(',', '.'):match('[%d%.]+')))
    return (str:lower():find('km') or value < 100) and value * 1000 or value
  end)
  return ok and finite(meters) and meters > 300 and meters < 100000 and meters or 0
end
local infoLength = lengthFromTrackInfo()

local function lapLength(sim)
  local saved = savedLength:get()
  if saved > 300 then return saved end
  if finite(sim.trackLengthM) and sim.trackLengthM > 300 then return sim.trackLengthM end
  if infoLength > 0 then return infoLength end
  return 5000 -- estimativa até fechar a primeira volta
end

local function startLap(complete)
  if lapDistance > 300 then
    endedAge = 0
    ended = { distance = lapDistance, complete = lapComplete, range = lineMax - lineMin }
  end
  lapDistance, lapComplete = 0, complete
  lineMin, lineMax = 2, -1
end

-- Chamado quando o carro é levado para outro lugar: boxes, reinício de sessão, replay.
local function restartRing()
  startLap(false)
  ended, lineSeen, settling, relocated = nil, false, 10, true
end
pcall(function() ac.onCarJumped(0, restartRing) end)
pcall(function() ac.onSessionStart(restartRing) end)

-- Tempo mostrado no painel: o do jogo, ou o contado desde o último reinício.
local function shownLapTime(car)
  return math.max(0, car.lapTimeMs - clockBase)
end

local function updateLap()
  local car, sim = ac.getCar(0), ac.getSim()
  if not car then return end
  local spline = finite(car.splinePosition) and car.splinePosition or 0
  local lapTime, lapCount = car.lapTimeMs, car.lapCount
  if not prevLapCount then -- o app pode abrir no meio da corrida
    prevLapTime, prevLapCount = lapTime, lapCount
    lineSeen = lapCount > 0
  end

  -- Salto de posição que o jogo não avisou: mais de 60 m entre dois quadros
  local pos = car.position:clone()
  if prevPos and finiteDistance(pos, prevPos) > 60 and settling == 0 then restartRing() end
  prevPos = pos

  endedAge = endedAge + 1
  if endedAge > 10 then ended = nil end

  if lapCount > prevLapCount then -- cruzou a linha de chegada
    startLap(true)
    local wholeLap = ended and (ended.complete or prevLapCount == 0 and ringBase == 0) -- desde a chegada ou o grid
    lineSeen, ringBase, clockBase, settling, relocated = true, 0, 0, 0, false
    if ended then
      if ended.complete or savedLength:get() < 300 then savedLength:set(ended.distance) end
      if ended.range > 0.9 then
        lineOk, lineOffset = true, spline
      elseif wholeLap then
        lineOk, lineOffset = false, 0
      end
      ended = nil
    end
  elseif lapCount < prevLapCount or lapTime < prevLapTime then -- sessão ou volta reiniciada
    -- o jogo pode zerar o relógio um quadro antes ou depois de contar a volta
    local justCrossed = lapComplete and lapDistance < 300 and lapCount == prevLapCount
    clockBase = 0
    startLap(justCrossed)
    if not justCrossed then lineSeen, settling = false, math.max(settling, 1) end
  else -- o relógio da volta para na pausa, então a distância também para
    lapDistance = lapDistance + math.abs(car.speedKmh) / 3.6 * math.min(1000, lapTime - prevLapTime) / 1000
  end
  prevLapTime, prevLapCount = lapTime, lapCount

  lineMin, lineMax = math.min(lineMin, spline), math.max(lineMax, spline)
  if lapDistance > 300 and lineMax - lineMin < 0.005 then lineOk = false end -- a pista não tem linha

  if lineOk and (spline > 0 and spline < 1) then
    local progress = (spline - lineOffset) % 1
    if settling > 0 then ringBase = progress end
    -- Logo atrás da chegada (grid ou boxes), o anel espera o carro cruzar a linha para acender
    if ringBase >= 0.9 and not lineSeen or progress < ringBase - 0.5 then ringBase = progress < 0.9 and 0 or ringBase end
    if progress < 0.9 then lineSeen = true end
    local done = ringBase < 0.9 and math.max(0, (progress - ringBase) / (1 - ringBase)) or 0
    lapProgress = lineSeen and done or 0
  else
    if settling > 0 then lapDistance = 0 end
    lapProgress = math.min(1, lapDistance / lapLength(sim))
  end
  if settling > 0 then
    if relocated then clockBase = lapTime end
    settling = settling - 1
    if settling == 0 then relocated = false end
  end
end

local lapUpdated = false
function script.update(dt)
  updateLap()
  lapUpdated = true
end

---------------------------------------------------------------------------------------------------
-- Painel de tempo
---------------------------------------------------------------------------------------------------

-- Contorno do painel, já com os cantos arredondados e a aba da posição.
local timeOutline = {}
do
  local function corner(cx, cy, r, from)
    for i = 0, 8 do
      local a = math.rad(from + 90 * i / 8)
      table.insert(timeOutline, cx + math.cos(a) * r)
      table.insert(timeOutline, cy + math.sin(a) * r)
    end
  end
  corner(82, 83, 38, 180)
  corner(1418, 83, 38, 270)
  corner(1418, 668, 38, 0)
  for _, v in ipairs { 1333, 706, 1248, 781, 810, 781, 725, 706 } do table.insert(timeOutline, v) end
  corner(82, 668, 38, 90)
end

local function insideTimePanel(x, y)
  if x < 46 or x > 1455 then return false end
  if y <= 706 then return true end
  local cut = (y - 706) * 85 / 75
  return y <= 779 and x > 725 + cut and x < 1333 - cut
end

-- Malha ondulada: superfície em perspectiva calculada uma única vez.
local meshLines = {}
do
  local function surface(u, v)
    local ridge = 533 - 122 * math.sin((u * 1410 - 710) / 1460 * TAU)
    local floor = 810 + 40 * math.sin(u * TAU * 0.9 + 2.4)
    local depth = v ^ 1.35
    local sway = 60 * math.sin(v * 2.6) * math.sin(u * 5 + 0.6)
    return 45 + u * 1410 + sway * (u * (1 - u) * 4), ridge + (floor - ridge) * depth
  end
  local function addLine(fn, steps)
    local current
    for i = 0, steps do
      local x, y = fn(i / steps)
      if insideTimePanel(x, y) then
        if not current then
          current = {}
          table.insert(meshLines, current)
        end
        table.insert(current, x)
        table.insert(current, y)
      else
        current = nil
      end
    end
  end
  for row = 0, 20 do addLine(function(t) return surface(t, row / 20) end, 80) end
  for col = 0, 26 do addLine(function(t) return surface(col / 26, t) end, 30) end
end

function script.windowTime(dt)
  local car, sim = ac.getCar(0), ac.getSim()
  if not car then return end
  beginPanel(34, 32, 1434, 760, settings.sizeTime)

  -- Fundo: retângulo de cantos arredondados mais a aba
  ui.drawRectFilled(vec2(ox + 44 * S, oy + 45 * S), vec2(ox + 1456 * S, oy + 706 * S), C.timeBg, 38 * S)
  polygon({ 725, 706 - 1 / S, 1333, 706 - 1 / S, 1248, 781, 810, 781 }, C.timeBg)

  for i = 0, 19 do
    local x = 90 + i * 66.1
    polygon({ x, 66, x + 32, 66, x + 64, 120, x + 32, 120 }, C.timeStripes)
  end

  for _, points in ipairs(meshLines) do
    ui.pathClear()
    for i = 1, #points, 2 do ui.pathLineTo(pt(points[i], points[i + 1])) end
    ui.pathStroke(C.timeMesh, false, 1)
  end

  ui.pathClear()
  for i = 1, #timeOutline, 2 do ui.pathLineTo(pt(timeOutline[i], timeOutline[i + 1])) end
  ui.pathStroke(C.timeBorder, true, px(10))

  local main, rest = splitTime(shownLapTime(car))
  local x = text(WIDE, main, 174, 113, 332, C.timeCurrent, 0, true)
  text(WIDE, rest, 86, x + 2, 332, C.timeCurrent, 0, true)

  text(WIDE_SLANTED, 'Best: ' .. lapTime(car.bestLapTimeMs), 62, 116, 475, C.timeBest)
  text(WIDE_SLANTED, 'Last: ' .. lapTime(car.previousLapTimeMs), 62, 116, 571, C.timeLast)

  -- Posição, reduzida se houver dois dígitos
  local pos, count = tostring(car.racePosition), '/' .. sim.carsCount
  local total = textWidth(WIDE, 'pos:', 58) + textWidth(WIDE, pos, 133) + textWidth(WIDE, count, 57)
  local k = math.min(1, 440 / total)
  x = 1029 - total * k / 2
  x = text(WIDE, 'pos:', 58 * k, x, 742, C.timePos)
  x = text(WIDE, pos, 133 * k, x, 742, C.timePos)
  text(WIDE, count, 57 * k, x, 742, C.timePos)
end

---------------------------------------------------------------------------------------------------
-- Painel de voltas
---------------------------------------------------------------------------------------------------

function script.windowLaps(dt)
  local car, sim = ac.getCar(0), ac.getSim()
  if not car then return end
  if not lapUpdated then updateLap() end -- garante o cálculo mesmo se `script.update` não rodar
  lapUpdated = false
  beginPanel(42, 46, 1004, 755, settings.sizeLaps)
  local cx, cy = 544, 423

  ellipseFill(cx, cy, 478, 353, C.lapsBg)
  ellipseStroke(cx, cy, 476, 351, C.lapsBorder, 43)

  tickRing(cx, cy, 366, 268, 431, 316, 94, -90 + 180 / 94, 360 / 94, lapProgress * 94, C.lapsOn, C.lapsOff, 12)

  local total = totalLaps(sim)
  local lap = car.lapCount + 1
  if total > 0 then lap = math.min(lap, total) end
  local label = total > 0 and string.format('%d/%d', lap, total) or tostring(lap)
  text(DIGITAL, 'laps', 96, cx, 385, C.lapsText, 0.5)
  text(DIGITAL, label, fitSize(DIGITAL, label, 147, 600), cx, 528, C.lapsText, 0.5)
end

---------------------------------------------------------------------------------------------------
-- Velocímetro
---------------------------------------------------------------------------------------------------

local CX, CY = 841, 600

-- Linha central do anel externo, a meio caminho entre a borda e o anel interno. As barras de drift,
-- core e frame seguem esta linha; `offset` afasta o ponto dela, em ângulo reto.
local MID_RX, MID_RY = 716, 497
local function midPoint(deg, offset)
  local a = math.rad(deg)
  local c, s = math.cos(a), math.sin(a)
  local nx, ny = c / MID_RX, s / MID_RY
  local n = math.sqrt(nx * nx + ny * ny)
  return CX + c * MID_RX + nx / n * offset, CY + s * MID_RY + ny / n * offset
end

-- Temperatura em riscos, da base até a metade do velocímetro: os acesos mostram o valor e os
-- apagados, o que falta até o limite. `side` = -1 à esquerda (core), 1 à direita (frame).
local BAR_WIDTH, BAR_TICKS = 50, 27
local function tempArc(side, value, range)
  local t = value and math.max(0, math.min(1, (value - TEMP_MIN) / (range.max - TEMP_MIN))) or 0
  local on = value and tempColor(value, range) or C.tempOff
  for i = 0, BAR_TICKS - 1 do
    local a = 90 - side * (32 + 58 * i / (BAR_TICKS - 1))
    local x1, y1 = midPoint(a, -BAR_WIDTH / 2)
    local x2, y2 = midPoint(a, BAR_WIDTH / 2)
    local lit = math.max(0, math.min(1, t * BAR_TICKS - i))
    line(x1, y1, x2, y2, lerpColor(C.tempOff, on, lit), 10)
  end
end

-- Barra de carga do jumpjack: segmentos que acendem da esquerda para a direita, passando por baixo.
-- Com a carga completa, todos ficam mais fortes.
local JACK_SEGMENTS = 24
local function drawJack(charge)
  local step, gap = 180 / JACK_SEGMENTS, 0.8
  for i = 0, JACK_SEGMENTS - 1 do
    local from = math.rad(180 - (i + 1) * step + gap)
    local to = math.rad(180 - i * step - gap)
    local lit = math.max(0, math.min(1, charge * JACK_SEGMENTS - i))
    local color = charge >= 0.995 and C.jackReady or lerpColor(C.jackOff, C.jackOn, lit)
    local c1, s1, c2, s2 = math.cos(from), math.sin(from), math.cos(to), math.sin(to)
    polygon({
      CX + c1 * 602, CY + s1 * 414, CX + c2 * 602, CY + s2 * 414,
      CX + c2 * 555, CY + s2 * 383, CX + c1 * 555, CY + s1 * 383,
    }, color)
  end
end

-- Barra de drift, na metade de cima do anel externo; mesma leitura e escala do app AllTheInfo.
-- Cresce a partir do topo para o lado da derrapagem. Os primeiros 60° ocupam dois terços de cada
-- lado, para dar mais detalhe onde o piloto passa a maior parte do tempo.
local DRIFT_SPAN = 80 -- graus do anel ocupados por cada lado
local DRIFT_DETAIL, DRIFT_LOOKAHEAD = 60, 0.3 -- graus; segundos à frente mostrados pela tendência
local driftLast, driftRate = nil, 0

local function driftToRing(angle)
  local a = math.min(180, math.abs(angle))
  local t = a <= DRIFT_DETAIL and a / DRIFT_DETAIL * 2 / 3 or 2 / 3 + (a - DRIFT_DETAIL) / (180 - DRIFT_DETAIL) / 3
  return 270 - (angle < 0 and -1 or 1) * t * DRIFT_SPAN
end

local function drawDrift(car, dt)
  local velocity = car.localVelocity
  local fade = math.max(0, math.min(1, (car.speedKmh - 2) / 8)) -- parado, o ângulo não tem sentido
  local angle = math.deg(math.atan2(velocity.x, velocity.z)) * fade
  if not finite(angle) then angle = 0 end

  -- Velocidade de mudança do ângulo, suavizada para a barra de tendência não tremer
  if dt > 0 and dt < 0.5 then
    local change = ((angle - (driftLast or angle) + 180) % 360 - 180) / dt
    driftRate = driftRate + (change - driftRate) * math.min(1, dt / 0.1)
  end
  driftLast = angle

  local width = 22
  local function bar(from, to, color, thickness)
    if math.abs(to - from) < 0.05 then return end
    if from > to then from, to = to, from end
    local steps = math.max(3, math.ceil((to - from) / 2))
    ui.pathClear()
    for i = 0, steps do ui.pathLineTo(pt(midPoint(from + (to - from) * i / steps, 0))) end
    ui.pathStroke(color, false, px(thickness))
  end
  local function tick(deg, half, color, thickness)
    local x1, y1 = midPoint(deg, -half)
    local x2, y2 = midPoint(deg, half)
    line(x1, y1, x2, y2, color, thickness)
  end

  bar(270 - DRIFT_SPAN, 270 + DRIFT_SPAN, C.driftScale, 5)
  for side = -1, 1, 2 do
    for _, mark in ipairs { 10, 20, 30, 40, 50, 60, 90, 120, 150, 180 } do
      tick(driftToRing(side * mark), mark % 60 == 0 and 18 or 11, C.driftScale, 5)
    end
  end

  local tip = driftToRing(angle)
  bar(270, tip, C.driftBar, width)
  -- Tendência: onde o ângulo estará em instantes, se continuar mudando no mesmo ritmo
  if math.abs(driftRate) > 3 then
    local ahead = math.max(-180, math.min(180, angle + driftRate * DRIFT_LOOKAHEAD))
    bar(tip, driftToRing(ahead), C.driftTrend, width * 0.4)
  end
  tick(270, 20, C.driftBar, 7)
end

-- Pedal no quarto livre do conta-giros: enche de baixo para a direita.
local PEDAL_FROM, PEDAL_TO = 85, 5 -- graus
local function drawPedal(value, rx, ry, on, off)
  local function bar(to, color)
    if PEDAL_FROM - to < 0.1 then return end
    ui.pathClear()
    ellipsePath(CX, CY, rx, ry, PEDAL_FROM, to, math.max(2, math.ceil((PEDAL_FROM - to) / 2)))
    ui.pathStroke(color, false, px(15))
  end
  value = finite(value) and math.max(0, math.min(1, value)) or 0
  bar(PEDAL_TO, off)
  bar(PEDAL_FROM + (PEDAL_TO - PEDAL_FROM) * value, on)
end

-- Luz da turbina: acende enquanto o pós-combustor está em uso, lido do mesmo canal do jumpjack.
local function boostLevel()
  local value = telemetryOk and not ac.isInReplayMode() and telemetry.turbineAfterburner or 0
  return finite(value) and value or 0
end

-- Quadro de cantos arredondados curvado sobre a linha central do anel, com `grow` unidades a mais
-- de cada lado. As partes se sobrepõem, por isso a cor precisa ser opaca.
local BOOST_HALF, BOOST_HEIGHT, BOOST_RADIUS = 14.6, 70, 12 -- graus, unidades, unidades
local function boostBox(grow, color)
  local radius = BOOST_RADIUS + grow
  local half = BOOST_HALF + grow / 12.5 -- 12,5 unidades por grau neste trecho
  local corner = radius / 12.5
  local function strip(reach, thickness)
    ui.pathClear()
    for i = 0, 16 do ui.pathLineTo(pt(midPoint(90 + reach - 2 * reach * i / 16, 0))) end
    ui.pathStroke(color, false, px(thickness))
  end
  local height = BOOST_HEIGHT + 2 * grow
  strip(half - corner, height)
  strip(half, height - 2 * radius)
  for x = -1, 1, 2 do
    for y = -1, 1, 2 do
      local cx, cy = midPoint(90 + x * (half - corner), y * (height / 2 - radius))
      ellipseFill(cx, cy, radius, radius, color)
    end
  end
end

-- Faixa simples sobre a linha central, usada nas camadas de luz.
local function boostBeam(reach, thickness, color)
  ui.pathClear()
  for i = 0, 20 do ui.pathLineTo(pt(midPoint(90 + reach - 2 * reach * i / 20, 0))) end
  ui.pathStroke(color, false, px(thickness))
end

local boostLight = 0 -- 0 apagado, 1 aceso; muda aos poucos, como uma lâmpada
local function drawBoost(level, dt)
  local target = level > 0.02 and 1 or 0
  boostLight = boostLight + (target - boostLight) * math.min(1, dt / (target == 1 and 0.05 or 0.14))
  if math.abs(target - boostLight) < 0.01 then boostLight = target end
  local k = boostLight

  -- Luz que vaza em volta do quadro
  if k > 0 then
    for i = 12, 1, -1 do
      boostBeam(BOOST_HALF - 1 + i * 0.32, BOOST_HEIGHT - 8 + i * 6, withAlpha(C.boostOn, 0.045 * k))
    end
  end

  local fill = lerpColor(C.speedBg, C.boostOn, k)
  boostBox(0, lerpColor(C.boostOff, C.boostOn, k))
  boostBox(-4, fill)
  -- Centro mais claro, como se a luz viesse de trás do vidro
  if k > 0 then
    for i = 1, 14 do
      boostBeam(BOOST_HALF - 0.9 - i * 0.62, (BOOST_HEIGHT - 12) * (1 - i / 17), lerpColor(fill, C.boostGlow, k * i / 14))
    end
  end
  -- "Boost" já vem curvado dentro da fonte
  text(DIGITAL, '}', 174, CX, CY + 540, lerpColor(C.boostOff, C.speedBg, k), 0.5)
end

local function gearName(gear)
  if gear < 0 then return 'R' end
  if gear == 1 then return '|' end -- na fonte, este caractere é um "1" mais largo, só para a marcha
  return gear == 0 and 'N' or tostring(gear)
end

function script.windowSpeed(dt)
  local car = ac.getCar(0)
  if not car then return end
  beginPanel(28, 30, 1626, 1140, settings.sizeSpeed)

  ellipseFill(CX, CY, 798, 555, C.speedBg)
  tempArc(-1, readTemp(CORE_CHANNEL), CORE_RANGE)
  tempArc(1, readTemp(FRAME_CHANNEL), FRAME_RANGE)
  drawDrift(car, dt)
  ellipseStroke(CX, CY, 797, 554, C.speedBorder, 20)

  drawJack(jackCharge(car, dt))

  -- Anel interno com brilho e marcadores
  for i = 3, 1, -1 do ellipseStroke(CX, CY, 642, 444, withAlpha(C.speedRing, 0.13), 9 + i * 11) end
  ellipseStroke(CX, CY, 642, 444, C.speedRing, 9)
  for i = 0, 7 do
    local a, da = math.rad(i * 45), math.rad(1.7)
    local function ring(ang, inset) return CX + math.cos(ang) * (642 - inset), CY + math.sin(ang) * (444 - inset) end
    local x1, y1 = ring(a - da, 0)
    local x2, y2 = ring(a + da, 0)
    local x3, y3 = ring(a, 30)
    polygon({ x1, y1, x2, y2, x3, y3 }, C.speedRing)
  end

  local limiter = car.rpmLimiter > 0 and car.rpmLimiter or 10000
  local rpm = math.max(0, math.min(1, car.rpm / limiter))
  -- Conta-giros: começa embaixo, no centro, e termina à direita; o quarto restante mostra os pedais
  tickRing(CX, CY, 458, 316, 507, 349, 71, 90, 270 / 70, rpm * 71, C.rpmOn, C.rpmOff, 5)
  line(CX, CY + 300, CX, CY + 356, rpm > 0 and C.rpmOn or C.rpmOff, 8)
  line(CX + 436, CY, CX + 514, CY, rpm >= 0.995 and C.rpmOn or C.rpmOff, 8)

  drawPedal(car.gas, 463, 316, C.throttleOn, C.throttleOff)
  drawPedal(car.brake, 499, 343, C.brakeOn, C.brakeOff)

  text(DIGITAL_SLANTED, 'Rpm', 33, CX - 4, 222, C.speedLabels, 0.5)
  -- "core" e "frame" já vêm curvados dentro da fonte, no mesmo traçado das barras
  text(DIGITAL, '{', 174, CX, CY + 540, C.tempNames, 0.5)
  drawBoost(boostLevel(), dt)

  -- Centro do conta-giros: destaque para a velocidade ou para a marcha, conforme a configuração
  local speed = tostring(math.floor(car.speedKmh * (settings.useMph and KMH_TO_MPH or 1) + 0.5))
  local unit = settings.useMph and 'Mph' or 'Kmh'
  local gear = gearName(car.gear)
  if settings.gearFocus then
    text(DIGITAL, gear, 300, CX - 4, 612, C.speedGear, 0.5)
    text(DIGITAL, speed, fitSize(DIGITAL, speed, 120, 400), CX - 4, 728, C.speedText, 0.5)
    text(DIGITAL_SLANTED, unit, 46, CX - 6, 784, C.speedLabels, 0.5)
  else
    text(DIGITAL, speed, fitSize(DIGITAL, speed, 225, 720), CX - 4, 607, C.speedText, 0.5)
    text(DIGITAL_SLANTED, unit, 60, CX - 6, 684, C.speedLabels, 0.5)
    text(DIGITAL, gear, 100, CX - 4, 780, C.speedGear, 0.5)
  end
end

---------------------------------------------------------------------------------------------------
-- Tela de configurações (engrenagem na barra de título de qualquer janela)
---------------------------------------------------------------------------------------------------

local function sizeSlider(key, label)
  local value, changed = ui.slider('##' .. key, settings[key] * 100, 30, 100, label .. ': %.0f%%')
  if changed then settings[key] = math.max(0.3, math.min(1, value / 100)) end
end

function script.windowSettings(dt)
  ui.header('General')
  if ui.checkbox('Speed in mph', settings.useMph) then settings.useMph = not settings.useMph end
  if ui.checkbox('Large gear, small speed', settings.gearFocus) then settings.gearFocus = not settings.gearFocus end
  sizeSlider('sizeTime', 'Time panel size')
  sizeSlider('sizeLaps', 'Laps panel size')
  sizeSlider('sizeSpeed', 'Speedometer size')

  ui.offsetCursorY(12)
  ui.header('Colors')
  for _, item in ipairs(COLORS) do
    local edited = settings[item[1]]:clone()
    ui.colorButton('##' .. item[1], edited, ui.ColorPickerFlags.PickerHueBar)
    if edited ~= settings[item[1]] then
      settings[item[1]] = edited
      reloadColors()
    end
    ui.sameLine()
    ui.text(item[2])
  end

  ui.offsetCursorY(8)
  if ui.button('Reset') then
    for _, item in ipairs(COLORS) do settings[item[1]] = item[3]:clone() end
    reloadColors()
  end
end
