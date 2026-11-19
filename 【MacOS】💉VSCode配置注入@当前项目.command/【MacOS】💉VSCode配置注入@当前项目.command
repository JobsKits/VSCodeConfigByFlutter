#!/bin/zsh
# shell: zsh
# 脚本自述：
# - 脚本名称：【MacOS】💉VSCode配置注入@当前项目.command
# - 核心用途：从指定仓库下载四份配置，核对后替换本工程 .vscode。
# - 影响范围：包装目录上一级的 .vscode；已有配置保留为独立备份。
# - 保护边界：--help / --dry-run 只读；真实写入只需原有一次 YES 确认，Ctrl+C 取消。
# >>> Jobs terminal style protection v1 >>>
# 临时保护当前终端配色，业务进程自行管理原有退出清理。
jobs_terminal_style_run() {
    # 无法可靠保存原色时，沿用脚本已有的纯文本约定。
    jobs_terminal_style_plain() {
        PLAIN_OUTPUT=1
        NO_COLOR=1
        FORCE_COLOR=0
        CLICOLOR=0
        ANSI_COLORS_DISABLED=1
        npm_config_color=false
        export PLAIN_OUTPUT NO_COLOR FORCE_COLOR CLICOLOR ANSI_COLORS_DISABLED npm_config_color
        if "$@"; then
            jobs_style_exit_status=0
        else
            jobs_style_exit_status=$?
        fi
        exit "$jobs_style_exit_status"
    }
    if [ ! -t 0 ] || [ ! -t 1 ] || [ -z "${TERM:-}" ] ||
       [ "${TERM:-}" = dumb ] || [ "${NO_COLOR+x}" = x ] ||
       [ "${PLAIN_OUTPUT:-0}" = 1 ] || [ "${IS_SOURCETREE_RUNTIME:-0}" = 1 ] ||
       env | LC_ALL=C grep -qiE '^(SOURCETREE|SOURCE_TREE)'; then
        if "$@"; then
            jobs_style_exit_status=0
        else
            jobs_style_exit_status=$?
        fi
        exit "$jobs_style_exit_status"
    fi
    if [ -n "${TMUX:-}${STY:-}" ]; then
        jobs_terminal_style_plain "$@"
    fi
    jobs_style_tty=$(tty 2>/dev/null) || jobs_terminal_style_plain "$@"
    if ! ps -o pgid= -o tpgid= -p "$$" 2>/dev/null |
         LC_ALL=C awk 'NF == 2 && $1 == $2 && $1 > 0 { foreground = 1 } END { exit !foreground }'; then
        jobs_terminal_style_plain "$@"
    fi
    case ${JOBS_TERMINAL_STYLE_OWNER:-} in
        ''|*[!0-9]*) ;;
        *)
            if [ "${JOBS_TERMINAL_STYLE_TTY:-}" = "$jobs_style_tty" ] &&
               kill -0 "$JOBS_TERMINAL_STYLE_OWNER" 2>/dev/null; then
                if "$@"; then
                    jobs_style_exit_status=0
                else
                    jobs_style_exit_status=$?
                fi
                exit "$jobs_style_exit_status"
            fi
            ;;
    esac
    jobs_style_stty=$(stty -g 2>/dev/null < /dev/tty) || jobs_terminal_style_plain "$@"
    jobs_style_saved=''
    jobs_style_saved_rows=''
    jobs_style_original_rows=''
    jobs_style_applied_rows=''
    jobs_style_changed=0
    jobs_style_applied_complete=0
    jobs_style_query_active=0
    jobs_style_recovery=''
    jobs_style_exit_status=0
    jobs_style_esc=$(printf '\033')
    jobs_style_bel=$(printf '\007')
    # 完整颜色帧有界重发；设置核验与退出恢复容忍帧外回车和明确方向键。
    jobs_terminal_style_query() {
        jobs_style_query_key=$1
        jobs_style_reply=''
        jobs_style_query_buffer=''
        jobs_style_query_target_reply=''
        jobs_style_query_target_normalized=''
        jobs_style_query_target_rgb=''
        jobs_style_query_st="${jobs_style_esc}\\"
        jobs_style_query_stale_count=0
        jobs_style_query_phase=${2:-strict}
        jobs_style_query_cr=$(printf '\r')
        jobs_style_query_lf=$(printf '\n.')
        jobs_style_query_lf=${jobs_style_query_lf%.}
        jobs_style_query_failure='未收到目标颜色的完整答复（最多 3 次查询，每次约 2 秒）'
        for jobs_style_query_round in 1 2 3; do
            printf '\033]%s;?\007' "$jobs_style_query_key" > /dev/tty || {
                jobs_style_query_failure='无法向原终端发送配色查询'
                return 1
            }
            for jobs_style_attempt in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do
                # 哨兵保留末尾换行，不能把只有回车的键盘输入误当成无答复。
                jobs_style_piece=$(dd bs=256 count=1 2>/dev/null < /dev/tty; printf '.')
                jobs_style_piece=${jobs_style_piece%.}
                jobs_style_query_buffer=$jobs_style_query_buffer$jobs_style_piece
                while [ -n "$jobs_style_query_buffer" ]; do
                    # 设置核验与退出恢复阶段允许帧外的明确控制键，普通文字仍然失败。
                    if [ "$jobs_style_query_phase" = cleanup ] || [ "$jobs_style_query_phase" = applied ]; then
                        jobs_style_query_control_sequence=''
                        jobs_style_query_control_partial=0
                        case $jobs_style_query_buffer in
                            "$jobs_style_query_cr"*) jobs_style_query_control_sequence=$jobs_style_query_cr ;;
                            "$jobs_style_query_lf"*) jobs_style_query_control_sequence=$jobs_style_query_lf ;;
                        esac
                        if [ -z "$jobs_style_query_control_sequence" ]; then
                            for jobs_style_query_direction in A B C D; do
                                for jobs_style_query_control_candidate in \
                                    "${jobs_style_esc}[${jobs_style_query_direction}" \
                                    "${jobs_style_esc}O${jobs_style_query_direction}" \
                                    "${jobs_style_esc}[1;2${jobs_style_query_direction}" \
                                    "${jobs_style_esc}[1;3${jobs_style_query_direction}" \
                                    "${jobs_style_esc}[1;4${jobs_style_query_direction}" \
                                    "${jobs_style_esc}[1;5${jobs_style_query_direction}" \
                                    "${jobs_style_esc}[1;6${jobs_style_query_direction}" \
                                    "${jobs_style_esc}[1;7${jobs_style_query_direction}" \
                                    "${jobs_style_esc}[1;8${jobs_style_query_direction}"; do
                                    case $jobs_style_query_buffer in
                                        "$jobs_style_query_control_candidate"*)
                                            jobs_style_query_control_sequence=$jobs_style_query_control_candidate
                                            break 2
                                            ;;
                                    esac
                                    case $jobs_style_query_control_candidate in
                                        "$jobs_style_query_buffer"*) jobs_style_query_control_partial=1 ;;
                                    esac
                                done
                            done
                        fi
                        if [ -n "$jobs_style_query_control_sequence" ]; then
                            jobs_style_phase_control_keys=$(( ${jobs_style_phase_control_keys:-0} + 1 ))
                            if [ "$jobs_style_phase_control_keys" -gt 64 ]; then
                                jobs_style_query_failure='本阶段已识别控制键超过 64 个，已停止自动恢复'
                                return 1
                            fi
                            jobs_style_query_buffer=${jobs_style_query_buffer#"$jobs_style_query_control_sequence"}
                            continue
                        fi
                        if [ "$jobs_style_query_control_partial" = 1 ]; then
                            break
                        fi
                    fi
                    case $jobs_style_query_buffer in
                        "$jobs_style_esc"|"$jobs_style_esc]") break ;;
                        "$jobs_style_esc]"*) ;;
                        *) jobs_style_query_failure='收到非配色查询输入，已停止读取'; return 1 ;;
                    esac
                    jobs_style_query_head=''
                    jobs_style_query_terminator=''
                    case $jobs_style_query_buffer in
                        *"$jobs_style_bel"*)
                            jobs_style_query_head=${jobs_style_query_buffer%%"$jobs_style_bel"*}
                            jobs_style_query_terminator=$jobs_style_bel
                            ;;
                    esac
                    case $jobs_style_query_buffer in
                        *"$jobs_style_query_st"*)
                            jobs_style_query_st_head=${jobs_style_query_buffer%%"$jobs_style_query_st"*}
                            if [ -z "$jobs_style_query_terminator" ] ||
                               [ "${#jobs_style_query_st_head}" -lt "${#jobs_style_query_head}" ]; then
                                jobs_style_query_head=$jobs_style_query_st_head
                                jobs_style_query_terminator=$jobs_style_query_st
                            fi
                            ;;
                    esac
                    [ -n "$jobs_style_query_terminator" ] || break
                    jobs_style_query_frame=$jobs_style_query_head$jobs_style_query_terminator
                    jobs_style_query_buffer=${jobs_style_query_buffer#"$jobs_style_query_frame"}
                    jobs_style_query_body=${jobs_style_query_head#"$jobs_style_esc]"}
                    case $jobs_style_query_body in
                        *';rgb:'*) ;;
                        *) jobs_style_query_failure='配色答复格式或 RGB 数据无效'; return 1 ;;
                    esac
                    jobs_style_query_frame_key=${jobs_style_query_body%%';rgb:'*}
                    case $jobs_style_query_frame_key in
                        10|11|12|'4;'[0-9]|'4;1'[0-5]) ;;
                        *) jobs_style_query_failure='收到不属于本次颜色协议的答复'; return 1 ;;
                    esac
                    jobs_style_query_frame_rgb=${jobs_style_query_body#"$jobs_style_query_frame_key;rgb:"}
                    jobs_style_query_frame_normalized=$(printf '%s\n' "$jobs_style_query_frame_rgb" | LC_ALL=C awk -F/ '
                        BEGIN { valid = 1 }
                        NR != 1 || NF != 3 { valid = 0; exit }
                        {
                            for (i = 1; i <= 3; i++) {
                                h = tolower($i)
                                if (length(h) < 1 || length(h) > 4 || h ~ /[^0-9a-f]/) {
                                    valid = 0
                                    exit
                                }
                                n = 0
                                for (j = 1; j <= length(h); j++) n = n * 16 + index("0123456789abcdef", substr(h, j, 1)) - 1
                                value[i] = int(n * 65535 / (16 ^ length(h) - 1) + 0.5)
                            }
                        }
                        END {
                            if (!valid || NR != 1) exit 1
                            printf "%d/%d/%d", value[1], value[2], value[3]
                        }
                    ')
                    if [ -z "$jobs_style_query_frame_normalized" ]; then
                        jobs_style_query_failure='配色答复格式或 RGB 数据无效'
                        return 1
                    fi
                    if [ "$jobs_style_query_frame_key" = "$jobs_style_query_key" ]; then
                        if [ -n "$jobs_style_query_target_reply" ] &&
                           [ "$jobs_style_query_target_normalized" != "$jobs_style_query_frame_normalized" ]; then
                            jobs_style_query_failure='同一颜色的重复答复不一致，已停止自动恢复'
                            return 1
                        fi
                        jobs_style_query_target_reply=$jobs_style_query_frame
                        jobs_style_query_target_normalized=$jobs_style_query_frame_normalized
                        jobs_style_query_target_rgb=$jobs_style_query_frame_rgb
                    else
                        jobs_style_query_stale_count=$((jobs_style_query_stale_count + 1))
                        if [ "$jobs_style_query_stale_count" -gt 128 ]; then
                            jobs_style_query_failure='收到过多旧颜色答复，已停止读取'
                            return 1
                        fi
                    fi
                done
                if [ -n "$jobs_style_query_target_reply" ] && [ -z "$jobs_style_query_buffer" ]; then
                    jobs_style_reply=$jobs_style_query_target_reply
                    jobs_style_normalized=$jobs_style_query_target_normalized
                    jobs_style_rgb=$jobs_style_query_target_rgb
                    return 0
                fi
            done
            # 残缺帧不能通过重发拼成另一个答复，更不能被当成键盘空输入。
            if [ -n "$jobs_style_query_buffer" ]; then
                jobs_style_query_failure='配色答复帧不完整，已停止自动恢复'
                return 1
            fi
        done
        return 1
    }
    # 查询可用不代表终端允许改色，按目标值核对实际生效结果。
    jobs_terminal_style_accepts_target() {
        jobs_style_requested_hex=''
        case $1 in
            10|12) jobs_style_requested_hex=ffffff ;;
            11) jobs_style_requested_hex=000000 ;;
            '4;'*)
                jobs_style_requested_index=0
                for jobs_style_requested_color in 000000 ff5f56 5fd787 ffd75f 5fafff d787ff 5fd7ff eeeeee 9e9e9e ff8787 87ffaf ffff87 87bfff ffafff afffff ffffff; do
                    if [ "4;$jobs_style_requested_index" = "$1" ]; then
                        jobs_style_requested_hex=$jobs_style_requested_color
                        break
                    fi
                    jobs_style_requested_index=$((jobs_style_requested_index + 1))
                done
                ;;
        esac
        [ -n "$jobs_style_requested_hex" ] || return 1
        printf '%s|%s\n' "$jobs_style_normalized" "$jobs_style_requested_hex" | LC_ALL=C awk -F'|' '
            function hexbyte(h) {
                return (index("0123456789abcdef", substr(h, 1, 1)) - 1) * 16 + index("0123456789abcdef", substr(h, 2, 1)) - 1
            }
            {
                if (split($1, actual, "/") != 3 || length($2) != 6) exit 1
                for (i = 1; i <= 3; i++) {
                    difference = actual[i] - hexbyte(substr($2, i * 2 - 1, 2)) * 257
                    if (difference < -255 || difference > 255) exit 1
                }
            }
        '
    }
    # 核验中断时重新读取当前值，只撤回仍等于本轮目标值的颜色。
    jobs_terminal_style_rollback() {
        jobs_style_rollback_issue='无法读取或设置原终端输入模式'
        jobs_style_rollback_safe=''
        jobs_style_rollback_conflicts=''
        jobs_style_phase_control_keys=0
        jobs_style_stty=$(stty -g 2>/dev/null < /dev/tty) || jobs_style_stty=''
        if [ -n "$jobs_style_stty" ] && stty -echo -icanon min 0 time 1 2>/dev/null < /dev/tty; then
            jobs_style_query_active=1
            jobs_style_rollback_ok=1
            while IFS='|' read -r jobs_style_key jobs_style_original_normalized jobs_style_original; do
                [ -n "$jobs_style_key" ] || continue
                if ! jobs_terminal_style_query "$jobs_style_key" cleanup; then
                    jobs_style_rollback_ok=0
                    jobs_style_rollback_issue="回退颜色项 $jobs_style_key：$jobs_style_query_failure"
                    break
                fi
                if [ "$jobs_style_normalized" = "$jobs_style_original_normalized" ]; then
                    continue
                elif jobs_terminal_style_accepts_target "$jobs_style_key"; then
                    jobs_style_rollback_safe=$jobs_style_rollback_safe$jobs_style_original
                else
                    jobs_style_rollback_conflicts="$jobs_style_rollback_conflicts $jobs_style_key"
                fi
            done <<JOBS_STYLE_ROLLBACK
$jobs_style_original_rows
JOBS_STYLE_ROLLBACK
            stty "$jobs_style_stty" 2>/dev/null < /dev/tty || { jobs_style_rollback_ok=0; jobs_style_rollback_issue='无法恢复原终端输入模式'; }
            jobs_style_query_active=0
            if [ "$jobs_style_rollback_ok" = 1 ] && printf '%s\033[0m' "$jobs_style_rollback_safe" > /dev/tty; then
                if [ -z "$jobs_style_rollback_conflicts" ]; then
                    rm -f "$jobs_style_recovery"
                    rmdir "${jobs_style_recovery%/*}" 2>/dev/null || :
                    return 0
                fi
                printf '检测到运行期间的配色变更，已保留这些项：%s\n' "$jobs_style_rollback_conflicts" >&2
                jobs_style_rollback_issue="核验中断后检测到其它配色变更：$jobs_style_rollback_conflicts"
            fi
        fi
        printf '终端配色未能安全自动恢复（%s）；确认覆盖当前配色后可运行：sh "%s"\n' "$jobs_style_rollback_issue" "$jobs_style_recovery" >&2
        return 1
    }
    # 检测到后续改色时只恢复仍由本次保护持有的项，保留独立恢复入口。
    jobs_terminal_style_cleanup() {
        jobs_style_result=$1
        trap '' HUP INT TERM
        if [ "$jobs_style_query_active" = 1 ]; then
            stty "$jobs_style_stty" 2>/dev/null < /dev/tty || :
            jobs_style_query_active=0
        fi
        if [ "$jobs_style_changed" = 1 ] && [ "$jobs_style_applied_complete" != 1 ]; then
            if jobs_terminal_style_rollback; then
                jobs_style_changed=0
            else
                [ "$jobs_style_result" -ne 0 ] || jobs_style_result=1
            fi
            if [ "${2:-}" = continue ]; then
                jobs_style_cleanup_status=$jobs_style_result
                return 0
            fi
            exit "$jobs_style_result"
        fi
        if [ "$jobs_style_changed" = 1 ]; then
            jobs_style_cleanup_ok=0
            jobs_style_cleanup_issue='无法读取或设置原终端输入模式，或临时配色未完成核验'
            jobs_style_conflicts=''
            jobs_style_restore_safe=''
            jobs_style_phase_control_keys=0
            if [ "$jobs_style_applied_complete" = 1 ]; then
                jobs_style_stty=$(stty -g 2>/dev/null < /dev/tty) || jobs_style_stty=''
                if [ -n "$jobs_style_stty" ] && stty -echo -icanon min 0 time 1 2>/dev/null < /dev/tty; then
                    jobs_style_query_active=1
                    jobs_style_cleanup_ok=1
                    while IFS='|' read -r jobs_style_key jobs_style_expected jobs_style_original; do
                        [ -n "$jobs_style_key" ] || continue
                        if ! jobs_terminal_style_query "$jobs_style_key" cleanup; then
                            jobs_style_cleanup_ok=0
                            jobs_style_cleanup_issue="颜色项 $jobs_style_key：$jobs_style_query_failure"
                            break
                        fi
                        if [ "$jobs_style_normalized" = "$jobs_style_expected" ]; then
                            jobs_style_restore_safe=$jobs_style_restore_safe$jobs_style_original
                        else
                            jobs_style_conflicts="$jobs_style_conflicts $jobs_style_key"
                        fi
                    done <<JOBS_STYLE_APPLIED
$jobs_style_applied_rows
JOBS_STYLE_APPLIED
                    stty "$jobs_style_stty" 2>/dev/null < /dev/tty || { jobs_style_cleanup_ok=0; jobs_style_cleanup_issue='无法恢复原终端输入模式'; }
                    jobs_style_query_active=0
                fi
            fi
            if [ "$jobs_style_cleanup_ok" = 1 ] && printf '%s\033[0m' "$jobs_style_restore_safe" > /dev/tty; then
                if [ -z "$jobs_style_conflicts" ]; then
                    rm -f "$jobs_style_recovery"
                    rmdir "${jobs_style_recovery%/*}" 2>/dev/null || :
                else
                    printf '检测到运行期间的配色变更，已保留这些项：%s\n' "$jobs_style_conflicts" >&2
                    printf '确认要覆盖后续改色时才使用恢复入口：sh "%s"\n' "$jobs_style_recovery" >&2
                    [ "$jobs_style_result" -ne 0 ] || jobs_style_result=1
                fi
            else
                printf '终端配色未能安全自动恢复（%s）；确认覆盖当前配色后可运行：sh "%s"\n' "$jobs_style_cleanup_issue" "$jobs_style_recovery" >&2
                [ "$jobs_style_result" -ne 0 ] || jobs_style_result=1
            fi
        fi
        if [ "${2:-}" = continue ]; then
            jobs_style_cleanup_status=$jobs_style_result
            return 0
        fi
        exit "$jobs_style_result"
    }
    trap 'jobs_terminal_style_cleanup "$jobs_style_exit_status"' 0
    trap 'jobs_style_exit_status=129; jobs_terminal_style_cleanup 129 continue; jobs_style_changed=0; exit 129' HUP
    trap 'jobs_style_exit_status=130; jobs_terminal_style_cleanup 130 continue; jobs_style_changed=0; exit 130' INT
    trap 'jobs_style_exit_status=143; jobs_terminal_style_cleanup 143 continue; jobs_style_changed=0; exit 143' TERM
    if ! stty -echo -icanon min 0 time 1 2>/dev/null < /dev/tty; then
        jobs_terminal_style_plain "$@"
    fi
    jobs_style_query_active=1
    jobs_style_probe_ok=1
    for jobs_style_key in 10 11 12 '4;0' '4;1' '4;2' '4;3' '4;4' '4;5' '4;6' '4;7' '4;8' '4;9' '4;10' '4;11' '4;12' '4;13' '4;14' '4;15'; do
        if ! jobs_terminal_style_query "$jobs_style_key"; then
            jobs_style_probe_ok=0
            break
        fi
        jobs_style_saved=$jobs_style_saved$jobs_style_reply
        jobs_style_original_rows="$jobs_style_original_rows$jobs_style_key|$jobs_style_normalized|$jobs_style_reply
"
        jobs_style_saved_rows="$jobs_style_saved_rows$jobs_style_key|$jobs_style_reply
"
    done
    stty "$jobs_style_stty" 2>/dev/null < /dev/tty || { jobs_style_exit_status=1; exit 1; }
    jobs_style_query_active=0
    if [ "$jobs_style_probe_ok" != 1 ]; then
        printf '%s\n' '终端不支持完整配色保存，或启动时收到其它输入；保留原配色并使用纯文本。' >&2
        jobs_terminal_style_plain "$@"
    fi
    jobs_style_recovery_dir=$(umask 077; mktemp -d "${TMPDIR:-/tmp}/jobs-terminal-style.XXXXXX") || jobs_terminal_style_plain "$@"
    jobs_style_recovery=$jobs_style_recovery_dir/restore.sh
    if ! (umask 077; {
        printf '#!/bin/sh\n'
        printf '[ -t 0 ] && [ "$(tty)" = '\''%s'\'' ] || { printf '\''请在原终端运行恢复入口。\\n'\'' >&2; exit 1; }\n' "$jobs_style_tty"
        printf 'printf '\''本操作会覆盖此终端当前配色。确认恢复脚本启动前的配色，请输入 YES：'\'' >&2\n'
        printf 'IFS= read -r jobs_restore_choice\n[ "$jobs_restore_choice" = YES ] || exit 1\n'
        printf 'printf '\''%%s\\033[0m'\'' '\''%s'\'' > /dev/tty\n' "$jobs_style_saved"
    } > "$jobs_style_recovery"); then
        printf '%s\n' '无法保存终端配色恢复入口；保留原配色并使用纯文本。' >&2
        jobs_terminal_style_plain "$@"
    fi
    printf '正在准备本次终端临时配色；强退后恢复入口：sh "%s"\n' "$jobs_style_recovery" >&2
    jobs_style_changed=1
    printf '\033]10;#ffffff\007\033]11;#000000\007\033]12;#ffffff\007' > /dev/tty
    jobs_style_index=0
    for jobs_style_color in 000000 ff5f56 5fd787 ffd75f 5fafff d787ff 5fd7ff eeeeee 9e9e9e ff8787 87ffaf ffff87 87bfff ffafff afffff ffffff; do
        printf '\033]4;%s;#%s\007' "$jobs_style_index" "$jobs_style_color" > /dev/tty
        jobs_style_index=$((jobs_style_index + 1))
    done
    printf '\033[0m' > /dev/tty
    jobs_style_stty=$(stty -g 2>/dev/null < /dev/tty) || { jobs_style_exit_status=1; exit 1; }
    stty -echo -icanon min 0 time 1 2>/dev/null < /dev/tty || { jobs_style_exit_status=1; exit 1; }
    jobs_style_query_active=1
    jobs_style_probe_ok=1
    jobs_style_targets_ok=1
    jobs_style_phase_control_keys=0
    while IFS='|' read -r jobs_style_key jobs_style_original; do
        [ -n "$jobs_style_key" ] || continue
        if ! jobs_terminal_style_query "$jobs_style_key" applied; then
            jobs_style_probe_ok=0
            break
        fi
        jobs_style_applied_rows="$jobs_style_applied_rows$jobs_style_key|$jobs_style_normalized|$jobs_style_original
"
        if ! jobs_terminal_style_accepts_target "$jobs_style_key"; then
            jobs_style_targets_ok=0
        fi
    done <<JOBS_STYLE_ORIGINAL
$jobs_style_saved_rows
JOBS_STYLE_ORIGINAL
    stty "$jobs_style_stty" 2>/dev/null < /dev/tty || { jobs_style_exit_status=1; exit 1; }
    jobs_style_query_active=0
    if [ "$jobs_style_probe_ok" != 1 ]; then
        printf '临时配色核验失败（颜色项 %s：%s），正在核对原色恢复。\n' "$jobs_style_key" "$jobs_style_query_failure" >&2
        jobs_terminal_style_cleanup 0 continue
        jobs_style_changed=0
        if [ "$jobs_style_cleanup_status" != 0 ]; then
            jobs_style_exit_status=1
            exit 1
        fi
        trap 'jobs_style_exit_status=129; jobs_terminal_style_cleanup 129 continue; jobs_style_changed=0; exit 129' HUP
        trap 'jobs_style_exit_status=130; jobs_terminal_style_cleanup 130 continue; jobs_style_changed=0; exit 130' INT
        trap 'jobs_style_exit_status=143; jobs_terminal_style_cleanup 143 continue; jobs_style_changed=0; exit 143' TERM
        printf '%s\n' '已恢复原配色并使用纯文本。' >&2
        jobs_terminal_style_plain "$@"
    fi
    if [ "$jobs_style_targets_ok" != 1 ]; then
        jobs_terminal_style_cleanup 0 continue
        jobs_style_changed=0
        if [ "$jobs_style_cleanup_status" != 0 ]; then
            jobs_style_exit_status=1
            exit 1
        fi
        trap 'jobs_style_exit_status=129; jobs_terminal_style_cleanup 129 continue; jobs_style_changed=0; exit 129' HUP
        trap 'jobs_style_exit_status=130; jobs_terminal_style_cleanup 130 continue; jobs_style_changed=0; exit 130' INT
        trap 'jobs_style_exit_status=143; jobs_terminal_style_cleanup 143 continue; jobs_style_changed=0; exit 143' TERM
        printf '%s\n' '终端未接受本次配色，已恢复原配色并使用纯文本。' >&2
        jobs_terminal_style_plain "$@"
    fi
    jobs_style_applied_complete=1
    printf '%s\n' '本次终端已临时使用黑底白字。' >&2
    JOBS_TERMINAL_STYLE_TTY=$jobs_style_tty
    JOBS_TERMINAL_STYLE_OWNER=$$
    export JOBS_TERMINAL_STYLE_TTY JOBS_TERMINAL_STYLE_OWNER
    if "$@"; then
        jobs_style_exit_status=0
    else
        jobs_style_exit_status=$?
    fi
    exit "$jobs_style_exit_status"
}
# 仅监督直接执行的入口；被 source 时不切换配色、不重新执行业务。
jobs_terminal_style_bootstrap() {
    jobs_style_bootstrap_script=$1
    shift
    if [ -n "${ZSH_VERSION:-}" ]; then
        case ${ZSH_EVAL_CONTEXT:-} in
            *:file|*:file:*) return 0 ;;
        esac
    elif [ -n "${BASH_VERSION:-}" ] && [ "${BASH_SOURCE:-$jobs_style_bootstrap_script}" != "$jobs_style_bootstrap_script" ]; then
        return 0
    fi
    if [ "${JOBS_TERMINAL_STYLE_REEXEC:-}" = "$jobs_style_bootstrap_script" ]; then
        unset JOBS_TERMINAL_STYLE_REEXEC
        return 0
    fi
    if [ ! -t 0 ] || [ ! -t 1 ] || [ -z "${TERM:-}" ] ||
       [ "${TERM:-}" = dumb ] || [ "${NO_COLOR+x}" = x ] ||
       [ "${PLAIN_OUTPUT:-0}" = 1 ] || [ "${IS_SOURCETREE_RUNTIME:-0}" = 1 ] ||
       [ -n "${TMUX:-}${STY:-}" ] ||
       env | LC_ALL=C grep -qiE '^(SOURCETREE|SOURCE_TREE)'; then
        return 0
    fi
    case ${JOBS_TERMINAL_STYLE_OWNER:-} in
        ''|*[!0-9]*) ;;
        *)
            if kill -0 "$JOBS_TERMINAL_STYLE_OWNER" 2>/dev/null &&
               [ "${JOBS_TERMINAL_STYLE_TTY:-}" = "$(tty 2>/dev/null)" ]; then
                return 0
            fi
            ;;
    esac
    JOBS_TERMINAL_STYLE_REEXEC=$jobs_style_bootstrap_script
    export JOBS_TERMINAL_STYLE_REEXEC
    jobs_terminal_style_run /bin/zsh "$jobs_style_bootstrap_script" "$@"
    jobs_style_bootstrap_result=$?
    exit "$jobs_style_bootstrap_result"
}
jobs_terminal_style_bootstrap "$0" "$@"
# <<< Jobs terminal style protection v1 <<<

SCRIPT_SOURCE="${(%):-%x}"
SCRIPT_DIR="${SCRIPT_SOURCE:A:h:h}"

# 只核对运行时，不擅自安装系统工具。
ensure_python_runtime() {
  command -v python3 >/dev/null || { print -u2 -- '需要 Python 3；不会自动安装。'; return 1; }
}
# Python 负责参数解析、原有一次 YES 确认和原子替换；Shell 不重复询问。
run_configuration_injector() {
  local injector_code
  injector_code="$(cat <<'PYTHON'
import argparse
import os
from pathlib import Path
import shutil
import stat
import subprocess
import sys
import tempfile

# JOBS_INPUT_CHOICE_STYLE_BEGIN
# 仅渲染终端提示选项；输入、默认值、EOF 和取消继续由原调用负责。
import os as _jobs_prompt_os
import re as _jobs_prompt_re
import sys as _jobs_prompt_sys


"""Inlineable native Python URL display helpers; no I/O or environment mutation."""
import re as _jobs_url_re


# 只提取展示副本中的URL；查询、编码和配对括号保持原文。
def jobs_url_ranges(text):
    pattern = r'''[A-Za-z][A-Za-z0-9+.-]*://[^\s<>"'\x1b]+'''
    punctuation = '，。；：！？、（）【】《》「」『』“”‘’'
    result = []
    offset = 0
    while True:
        match = _jobs_url_re.search(pattern, text[offset:])
        if match is None:
            return result
        start = offset + match.start()
        url = match.group()
        for mark in punctuation:
            at = url.find(mark)
            if at >= 0:
                url = url[:at]
        while url:
            last = url[-1]
            unmatched = any(last == close and url.count(close) > url.count(opening)
                            for opening, close in (('(', ')'), ('[', ']'), ('{', '}')))
            if last in '.,;:!?' or unmatched:
                url = url[:-1]
            else:
                break
        result.append((start, start + len(url)))
        offset = start + len(url)


# 遮蔽地址，避免选项分段把URL路径中的Enter或查询分隔符当成询问语法。
def jobs_url_mask(text):
    output, tokens, offset, number = [], [], 0, 0
    for start, end in jobs_url_ranges(text):
        number += 1
        token = '\x02U' + str(number) + '\x03'
        while token in text:
            number += 1
            token = '\x02U' + str(number) + '\x03'
        output.extend((text[offset:start], token))
        tokens.append((token, text[start:end]))
        offset = end
    output.append(text[offset:])
    return ''.join(output), tokens


# 只给展示字符串着色，ANSI单独映射到可见字符，原上下文样式按顺序恢复。
def jobs_url_render(text, color=False):
    control = _jobs_url_re.compile(r'\x1b\][^\x1b\x07]*(?:\x07|\x1b\\)|\x1b\[[0-?]*[ -/]*[@-~]')
    sgr = _jobs_url_re.compile(r'\x1b\[[0-9;:]*m')
    value = control.sub(lambda match: match.group() if color and sgr.fullmatch(match.group()) else '', str(text))
    if not color:
        return value
    styles, pieces, length, offset = {}, [], 0, 0
    for match in sgr.finditer(value):
        part = value[offset:match.start()]
        pieces.append(part)
        length += len(part)
        styles[length] = styles.get(length, '') + match.group()
        offset = match.end()
    pieces.append(value[offset:])
    visible = ''.join(pieces)
    ranges = jobs_url_ranges(visible)
    starts = {start for start, _ in ranges}
    ends = {end - 1 for _, end in ranges}
    active, output, in_url = '', [], False
    for index in range(len(visible) + 1):
        if index in styles:
            tokens = styles[index]
            output.append(tokens)
            for match in sgr.finditer(tokens):
                token = match.group()
                fields = token[2:-1].split(';')
                reset, item = token == '\x1b[m', 0
                while item < len(fields):
                    field = fields[item]
                    if field == '0':
                        reset = True
                    if field in ('38', '48', '58') and item + 1 < len(fields):
                        mode = fields[item + 1]
                        item += 4 if mode == '2' else 2 if mode == '5' else 0
                    item += 1
                if reset:
                    active = ''
                active += token
            if in_url:
                output.append('\x1b[32;4m')
        if index == len(visible):
            break
        if index in starts:
            output.append('\x1b[32;4m')
            in_url = True
        output.append(visible[index])
        if index in ends:
            output.extend(('\x1b[0m', active))
            in_url = False
    return ''.join(output)


def jobs_prompt_render(text, stream=None, question=False):
    """显式询问突出青色题干；日志与普通展示仅保持原选项样式。"""
    stream = _jobs_prompt_sys.stdout if stream is None else stream
    plain = jobs_url_render(text, color=False)
    environment = _jobs_prompt_os.environ
    if ('NO_COLOR' in environment or not environment.get('TERM') or
            environment.get('TERM') == 'dumb' or environment.get('PLAIN_OUTPUT') == '1' or
            environment.get('IS_SOURCETREE_RUNTIME') == '1' or
            any(key.upper().startswith(('SOURCETREE', 'SOURCE_TREE')) for key in environment) or
            not _jobs_prompt_sys.stdin.isatty() or not stream.isatty()):
        return plain
    red = _jobs_prompt_re.compile(r'(?:输入)?(?:任意|任何)(?:非空)?(?:字符|内容|输入|键)|非空(?:字符|内容|输入)?|其它输入|其他输入|\bType (?:anything|any\S*)|\bPress any key', _jobs_prompt_re.I)
    green = _jobs_prompt_re.compile(r'(?:直接|仅|只需|只|按下|按)?\s*(?:回车|回車)|\b(?:Enter|Return)\b', _jobs_prompt_re.I)
    plain, url_tokens = jobs_url_mask(plain)
    if not question and not red.search(plain) and not green.search(plain):
        return jobs_url_render(text, color=True)

    def eligible_green(value):
        match = green.search(value)
        if match is None:
            return None
        prefix = _jobs_prompt_re.sub('[“”‘’「」『』\"\x27]', '', value[:match.start()])
        if _jobs_prompt_re.search(r'(?:空格|Space)\s*(?:后|再|并|then)?\s*$', prefix, _jobs_prompt_re.I):
            return None
        if _jobs_prompt_re.search(r'(?:输入|键入|填写|Type)[^；;|]*[A-Za-z0-9_+-]+\s*(?:后|再|并)?\s*$', prefix, _jobs_prompt_re.I):
            return None
        return match

    def segment(value, inherited=0, is_question=False):
        if not value:
            return value
        arbitrary, enter = red.search(value), eligible_green(value)
        if not inherited and arbitrary and enter and enter.start() < arbitrary.start():
            left, right = value[:arbitrary.start()], value[arbitrary.start():]
            connector = _jobs_prompt_re.search(r'(?:或者|或)\s*$', left)
            if connector:
                return segment(left[:connector.start()], 0, is_question) + connector.group() + segment(right, 31)
            return segment(left, 0, is_question) + segment(right, 31)
        if not inherited and arbitrary and enter and arbitrary.start() < enter.start():
            connector = _jobs_prompt_re.search(r'或\s*(?:直接|仅|只需|只|按下|按)?(?:回车|回車)', value)
            if connector:
                return segment(value[:connector.start()], 31, is_question) + '或' + segment(value[connector.start() + 1:])
        match = arbitrary or enter
        kind = inherited or (31 if arbitrary else 32 if enter else 0)
        if not kind:
            return ('\x1b[1;36m' + value + '\x1b[0m') if is_question and value.strip() else value
        start = 0 if inherited else match.start()
        prefix = value[:start]
        if is_question and prefix.strip():
            prefix = '\x1b[1;36m' + prefix + '\x1b[0m'
        return prefix + f'\x1b[1;{kind}m' + value[start:] + '\x1b[0m'

    output, inherited, depth, question_body = [], 0, 0, bool(question)
    parts = _jobs_prompt_re.split(r'([；;/|，,、？?：:=＝（）()\[\]【】\n])', plain)
    for index in range(0, len(parts), 2):
        part = parts[index]
        output.append(segment(part, inherited, question_body))
        if inherited or red.search(part) or eligible_green(part):
            question_body = False
        if index + 1 >= len(parts):
            break
        boundary = parts[index + 1]
        output.append(boundary)
        if boundary in '（([【':
            depth += 1
            inherited = 31 if red.search(part) else 32 if eligible_green(part) else inherited
        elif boundary in '）)]】':
            depth = max(0, depth - 1)
        elif boundary in '：:=＝':
            if not inherited:
                inherited = 31 if red.search(part) else 32 if eligible_green(part) else 0
        elif not depth:
            inherited = 0
    formatted = ''.join(output)
    for token, url in url_tokens:
        formatted = formatted.replace(token, url)
    return jobs_url_render(formatted, color=True)


def jobs_prompt_print(*values, sep=' ', end='\n', file=None, flush=False):
    stream = _jobs_prompt_sys.stdout if file is None else file
    print(jobs_prompt_render(sep.join(str(value) for value in values), stream), end=end, file=stream, flush=flush)
# JOBS_INPUT_CHOICE_STYLE_END


REPO_URL = 'https://github.com/JobsKits/VScodeConfigByFlutter.git'
CONFIG_FILES = ('settings.json', 'extensions.json', 'launch.json', 'tasks.json')
ROOT = Path(sys.argv[1]).resolve(strict=True)


# 首屏说明与原有危险确认共用一次交互；演练不联网、不创建文件。
def show_script_intro():
    jobs_prompt_print('\033[1;31m【MacOS】💉VSCode配置注入@当前项目.command\033[0m')
    jobs_prompt_print('\033[0;34m核心用途：下载四份 VS Code 配置，校验后替换当前工程 .vscode。\033[0m')
    jobs_prompt_print('\033[0;34m影响范围：' + str(ROOT / '.vscode') + '；原配置保留为独立备份。\033[0m')
    jobs_prompt_print('\033[0;34m来源：' + REPO_URL + '\033[0m')
    jobs_prompt_print('\033[0;34m日志：进度和备份路径显示于当前终端；Ctrl+C 取消。\033[0m')


# 同盘 staging 完成下载和验证后才替换，失败时保留或恢复原目录。
def inject(dry_run):
    show_script_intro()
    target = ROOT / '.vscode'
    if target.is_symlink() or (target.exists() and not target.is_dir()):
        raise RuntimeError('.vscode 必须是实际目录；不跟随符号链接。')
    jobs_prompt_print('目标：' + str(target), flush=True)
    jobs_prompt_print('来源：' + REPO_URL, flush=True)
    jobs_prompt_print('仅导入 settings / extensions / launch / tasks.json；旧 .vscode 将完整保留为备份。', flush=True)
    if dry_run:
        jobs_prompt_print('预览结束，未联网、未修改文件。')
        return
    if not sys.stdin.isatty():
        raise RuntimeError('写入需交互终端确认；非交互检查请使用 --dry-run。')
    if input(jobs_prompt_render('精确输入 YES 下载并替换；其它输入取消：', question=True)) != 'YES':
        jobs_prompt_print('已取消。')
        return
    for variable in ('GIT_DIR', 'GIT_WORK_TREE', 'GIT_INDEX_FILE', 'GIT_COMMON_DIR'):
        if os.environ.get(variable):
            raise RuntimeError('请清除外部 Git 定位变量：' + variable)
    if not shutil.which('git'):
        raise RuntimeError('未找到 Git。')
    backup = None
    # 临时目录与目标同盘，提交新目录时使用 rename；网络和复制失败不触碰旧目录。
    with tempfile.TemporaryDirectory(prefix='.jobs-vscode-stage-', dir=ROOT) as temporary:
        stage = Path(temporary)
        environment = dict(os.environ, GIT_TERMINAL_PROMPT='0')
        subprocess.run(['git', '-c', 'core.hooksPath=/dev/null', '-c', 'core.fsmonitor=false',
                        'clone', '--depth=1', '--no-recurse-submodules', '--', REPO_URL,
                        str(stage / 'repo')], env=environment, check=True, timeout=180)
        ready = stage / 'ready'
        ready.mkdir()
        for name in CONFIG_FILES:
            source = stage / 'repo' / name
            metadata = source.lstat()
            if not stat.S_ISREG(metadata.st_mode) or not metadata.st_size:
                raise RuntimeError('缺少有效的普通配置文件：' + name)
            # VS Code 使用 JSONC，保留注释与尾逗号，不强制改写为 JSON。
            source.read_text(encoding='utf-8-sig')
            shutil.copy2(source, ready / name)
        if target.is_symlink() or (target.exists() and not target.is_dir()):
            raise RuntimeError('下载期间 .vscode 类型发生变化，已停止。')
        try:
            if target.exists():
                backup = Path(tempfile.mkdtemp(prefix='.vscode-backup-', dir=ROOT)) / '.vscode'
                target.rename(backup)
                jobs_prompt_print('原配置备份：' + str(backup), flush=True)
            ready.rename(target)
        except BaseException:
            if backup is not None and backup.exists():
                if not target.exists() and not target.is_symlink():
                    backup.rename(target)
                    backup.parent.rmdir()
                    jobs_prompt_print('替换失败，已恢复原配置。', file=sys.stderr)
                else:
                    jobs_prompt_print('替换失败，原配置保留于：' + str(backup), file=sys.stderr)
            raise
    jobs_prompt_print('完成：' + str(target))
    if backup is not None:
        jobs_prompt_print('确认新配置可用后可自行归档备份：' + str(backup))


parser = argparse.ArgumentParser(description='安全下载并替换脚本所在目录的 VS Code 配置')
parser.add_argument('--dry-run', action='store_true')
args = parser.parse_args(sys.argv[2:])
dry_run = os.environ.get('DRY_RUN', '0')
if dry_run not in {'0', '1'}:
    parser.error('DRY_RUN 只能为 0 或 1')
try:
    inject(args.dry_run or dry_run == '1')
except (KeyboardInterrupt, EOFError):
    jobs_prompt_print('已取消；如已显示备份路径，请核对该目录。', file=sys.stderr)
    sys.exit(130)
except (OSError, RuntimeError, UnicodeError, subprocess.SubprocessError) as error:
    jobs_prompt_print('配置注入失败：' + str(error), file=sys.stderr)
    sys.exit(1)
PYTHON
)"
  command python3 -c "$injector_code" "$SCRIPT_DIR" "$@"
}

# 入口只编排职责，错误码由各步骤原样向上传递。
main() {
  ensure_python_runtime || return $? # 核对现有 Python 3。
  run_configuration_injector "$@" # 解析参数、自述确认并执行配置事务。
}

main "$@"
