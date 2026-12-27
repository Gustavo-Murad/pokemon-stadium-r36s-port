#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-only
# Pokémon Stadium Trilogy (Kyujo Trilogy, GPL-3.0) - binário nativo aarch64 com OpenGL ES 3.
# Testado: RG52 Mini (dArkOS do mamaich), R36H Pro Max (DavOS), R36S (dArkOSen). Pede glibc 2.38 ou mais nova. Select+Start sai.
# Fecha o EmulationStation durante o jogo e o religa ao sair.
# ROMs do usuário em ports/pokestadium/roms (N64: Stadium USA, Stadium 2 USA; GB/GBC opcionais para a Transfer Pak).
# Arquivos opcionais na pasta pokestadium: "keepes" (não fecha o ES).
SELF=$(readlink -f "$0")
port_dir="$(dirname "$SELF")/pokestadium"
if [ -z "${PORT_DETACHED:-}" ] && [ ! -f "$port_dir/keepes" ] \
   && systemctl is-active --quiet emulationstation 2>/dev/null \
   && command -v systemd-run >/dev/null && sudo -n true 2>/dev/null; then
  exec sudo -n systemd-run --unit=pokestadium-port --collect --wait --quiet \
    --uid="$(id -un)" --gid="$(id -gn)" -p "ExecStopPost=+/bin/systemctl start emulationstation" \
    -E PORT_DETACHED=1 -E HOME="$HOME" -E TERM="${TERM:-linux}" -E LANG="${LANG:-C.UTF-8}" \
    -E PS_EXTRA="${PS_EXTRA:-}" -E PS_SHOT="${PS_SHOT:-}" /bin/bash "$SELF"
fi
cd "$port_dir" || exit 1
exec > "$port_dir/log.txt" 2>&1
echo "Pokemon Stadium Trilogy - $(date) - $(uname -m) - $(ldd --version 2>&1 | head -1)"
if [ "${PORT_DETACHED:-}" = 1 ] && systemctl is-active --quiet emulationstation 2>/dev/null; then
  sudo -n systemctl stop emulationstation; sleep 1
fi
sudo -n chmod 666 /dev/tty1 2>/dev/null
say() { echo "$*"; { printf '\033c\n\n  %s\n' "$*" > /dev/tty1; } 2>/dev/null; }
fail() { say "$*"; sleep 10; exit 1; }
# primeira abertura: configuração pronta (jogos e cartuchos já escolhidos); uma configuração que já existe nunca é trocada
[ -f trilogy.cfg ] || { [ -f trilogy.cfg.padrao ] && cp trilogy.cfg.padrao trilogy.cfg && echo "configuração inicial criada"; }
# a mesma pasta serve em consoles com os ports em /roms ou /roms2: troca o começo dos caminhos guardados nas configurações
for f in trilogy.cfg saves/kyujo/kyujo.cfg saves/kyujo0/*.cfg saves/kyujo2/Kyujo2.cfg; do
  [ -f "$f" ] && grep -E '=/roms2?/ports/pokestadium/' "$f" | grep -vqF "=$port_dir/" \
    && sed -i -E "s#=/roms2?/ports/pokestadium/#=$port_dir/#" "$f" && echo "caminhos corrigidos: $f"
done
# sistemas antigos (ArkOS original): avisar em vez de voltar ao menu sem explicação
glibc=$(ldd --version 2>/dev/null | head -1 | grep -oE '[0-9]+\.[0-9]+$')
[ -z "$glibc" ] || [ "$(printf '2.38\n%s\n' "$glibc" | sort -V | head -1)" = 2.38 ] || fail "Este port pede um sistema com glibc 2.38 ou mais nova (dArkOS, dArkOSen, DavOS). Aqui: $glibc"
BIN="$port_dir/KyujoTrilogy"
chmod +x "$BIN" 2>/dev/null
[ -x "$BIN" ] || fail "Falta o KyujoTrilogy na pasta ports/pokestadium"
[ -n "$(find roms -maxdepth 2 -type f \( -iname '*.z64' -o -iname '*.n64' -o -iname '*.v64' \) 2>/dev/null | head -1)" ] || fail "Coloque as ROMs (Pokemon Stadium USA e Stadium 2 USA) em ports/pokestadium/roms"
# banco de controles do sistema (mapa por etiqueta)
for db in /opt/inttools/gamecontrollerdb.txt /roms/ports/PortMaster/gamecontrollerdb.txt \
          /opt/system/Tools/PortMaster/gamecontrollerdb.txt /roms2/ports/PortMaster/gamecontrollerdb.txt; do
  [ -f "$db" ] && { export SDL_GAMECONTROLLERCONFIG_FILE="$db"; break; }
done
export KYUJO_TRILOGY_HOME="$port_dir"
export KYUJO_TRILOGY_NO_DIALOG=1
export LD_LIBRARY_PATH="$port_dir/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export SDL_VIDEO_EGL_DRIVER="${SDL_VIDEO_EGL_DRIVER:-libEGL.so.1}"
# Stadium 2 (render por software) mostra o quadro por SDL_UpdateWindowSurface: no KMSDRM girado só aparece via textura GLES
export SDL_FRAMEBUFFER_ACCELERATION="${SDL_FRAMEBUFFER_ACCELERATION:-opengles2}"
# Sem gptokeyb: o menu do Kyujo lê teclado e controle ao mesmo tempo, e as setas do gptokeyb
# duplicavam cada toque do D-pad. Select+Start sai pelo exitwatch.py (lê o evdev, não injeta teclas).
GPTK=
command -v python3 >/dev/null && [ -f "$port_dir/exitwatch.py" ] && python3 "$port_dir/exitwatch.py" "$port_dir" KyujoTrilogy &
# RK3326 (R36S, R36H Pro Max): o som do Stadium 1 (microcódigo do RSP interpretado) leva 9–12 ms por quadro e o jogo
# cai para 55–57 quadros/s, gerando menos som do que a saída consome (cortes). O MuradOS limita a CPU a 1296 MHz;
# durante o jogo a CPU vai a 1512 MHz em "performance" (cortes de ~16–50 para ~5 por minuto) e volta ao valor original ao sair.
# Arquivo opcional "keepcpu" na pasta pokestadium desliga isso.
cpu_restore() {
  local s c r g m f
  for s in $CPU_SAVE; do
    c=${s%%:*}; r=${s#*:}; g=${r%%:*}; m=${r#*:}
    # com o chip quente (70 °C) o kernel mostra aqui o limite temporário dele, não o do sistema: não gravar menos que 1296 MHz
    [ "$CPU_HOT" = 1 ] && [ "$m" -lt 1296000 ] && m=1296000
    # DavOS: valores oficiais do sistema, melhores que os lidos no momento
    [ -r /etc/cpu-settings.conf ] && { f=$(sed -n 's/^FREQ=//p' /etc/cpu-settings.conf); [ -n "$f" ] && m=$f; f=$(sed -n 's/^GOV=//p' /etc/cpu-settings.conf); [ -n "$f" ] && g=$f; }
    echo "$m" | sudo -n tee "$c/scaling_max_freq" >/dev/null
    echo "$g" | sudo -n tee "$c/scaling_governor" >/dev/null
    echo "CPU devolvida: $g $m"
  done
  CPU_SAVE=
}
CPU_SAVE= CPU_HOT=0
if tr -d '\0' < /proc/device-tree/compatible 2>/dev/null | grep -q rk3326 && [ ! -f "$port_dir/keepcpu" ] && sudo -n true 2>/dev/null; then
  [ "$(cat /sys/class/thermal/thermal_zone0/temp 2>/dev/null || echo 0)" -ge 70000 ] && CPU_HOT=1
  # os núcleos podem dividir a mesma política (cpufreq/policyN): guardar todos antes de mudar qualquer um
  for c in /sys/devices/system/cpu/cpufreq/policy[0-9]*; do
    [ -f "$c/scaling_max_freq" ] && CPU_SAVE="$CPU_SAVE $c:$(cat "$c/scaling_governor"):$(cat "$c/scaling_max_freq")"
  done
  # devolve os valores também se o port for encerrado à força (systemctl stop); antes a CPU ficava em "performance"
  trap cpu_restore EXIT; trap 'exit 143' TERM INT HUP
  for s in $CPU_SAVE; do
    c=${s%%:*}
    cat "$c/cpuinfo_max_freq" | sudo -n tee "$c/scaling_max_freq" >/dev/null
    echo performance | sudo -n tee "$c/scaling_governor" >/dev/null
  done
  echo "CPU: $(cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_cur_freq) kHz durante o jogo"
fi
# testes: PS_SHOT=1 liga a captura de tela por glReadPixels (psshot.so), para aparelhos sem kmsgrab
[ "${PS_SHOT:-}" = 1 ] && [ -f "$port_dir/psshot.so" ] && export LD_PRELOAD="$port_dir/psshot.so${LD_PRELOAD:+:$LD_PRELOAD}"
ulimit -c 0
free -m | head -3
# diagnóstico: arquivo "gbtrace" na pasta liga o registro de cada acesso ao Transfer Pak
[ -f "$port_dir/gbtrace" ] && export KYUJO_GBPAK_TRACE=200000000
# guarda os logs das últimas sessões (o jogo reescreve o log a cada abertura); mantém os 15 mais novos
ts=$(date +%m%d-%H%M%S); mkdir -p "$port_dir/logs-anteriores"
for g in kyujo0 kyujo kyujo2; do for l in "$port_dir"/saves/$g/*log*.txt; do [ -f "$l" ] && cp "$l" "$port_dir/logs-anteriores/$ts-$g-$(basename "$l")"; done; done
ls -1t "$port_dir/logs-anteriores"/* 2>/dev/null | tail -n +16 | tr '\n' '\0' | xargs -0 -r rm -f
"$BIN" ${PS_EXTRA:-} &
BINPID=$!
wait $BINPID
rc=$?
echo "saiu com código $rc"
cpu_restore
[ -n "$GPTK" ] && pkill -f "$(basename "$GPTK") -1 KyujoTrilogy" 2>/dev/null
exit $rc
