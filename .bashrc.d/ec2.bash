# EC2 インスタンスを「Name タグ / 状態 / プライベート IP / パブリック IP」で一覧表示（aws.bash の関数を使う）
#   terminated・shutting-down（削除済み・削除中）は除く
#   ec2ls           : saml2aws の default アカウント
#   ec2ls -p        : アカウントを peco で選択（「+ 新規作成」で追加）
#   ec2ls -p <name> : 指定したアカウント
_EC2_LIST_STATES=pending,running,stopping,stopped
# _ec2_list <region> [states]
_ec2_list() {
  aws ec2 describe-instances --region "$1" --filters "Name=instance-state-name,Values=${2:-$_EC2_LIST_STATES}" \
    --query 'Reservations[].Instances[].[Tags[?Key==`Name`]|[0].Value, State.Name, PrivateIpAddress, PublicIpAddress]' \
    --output text | sort | column -t -s $'\t'
}
ec2ls() {
  local -x AWS_PROFILE
  _aws_use_account "$@" || return
  _ec2_list "$(_aws_region)"
}

# ec2ls の一覧（running のみ）から peco でインスタンスを選んで ssh 接続（ssm.bash の _ssm_valid_user も使う）
#   ec2ssh            : saml2aws の default アカウント・プライベート IP で接続
#   ec2ssh -p [name]     : アカウントを選択（ec2ls と同じ）
#   ec2ssh -u <user>     : <user>@<ip> で接続（省略時は ~/.ssh/config に従う）
#   ec2ssh -P            : パブリック IP で接続
#   ec2ssh ... -- <args> : -- 以降は ssh にそのまま渡す（例: -- -i ~/.ssh/key.pem）
_EC2SSH_USAGE='使い方: ec2ssh [-p [name]] [-u user] [-P] [-- ssh_args...]'
# 選択行の末尾から IP を取る（Name タグに空白があっても崩れないように）
#   _ec2_pick_ip <line> [public]
_ec2_pick_ip() {
  local ip
  if [ -n "$2" ]; then
    ip=$(echo "$1" | awk '{print $NF}')
  else
    ip=$(echo "$1" | awk '{print $(NF-1)}')
  fi
  [ "$ip" = None ] && { echo "選択したインスタンスに IP がありません: $1" >&2; return 1; }
  echo "$ip"
}
ec2ssh() {
  local region line ip user public account_args=()
  local -x AWS_PROFILE
  while [ $# -gt 0 ]; do
    case "$1" in
      -p)
        account_args=(-p)
        # -p の直後がオプションでなければアカウント名として扱う
        if [ -n "${2:-}" ] && [ "${2#-}" = "$2" ]; then
          account_args+=("$2")
          shift
        fi ;;
      -u)
        _ssm_valid_user "${2:-}" || return
        user=$2
        shift ;;
      -P) public=1 ;;
      --) shift; break ;;
      *) echo "$_EC2SSH_USAGE" >&2; return 1 ;;
    esac
    shift
  done
  _aws_use_account "${account_args[@]}" || return
  region=$(_aws_region)
  line=$(_ec2_list "$region" running | peco) || return
  [ -z "$line" ] && return
  ip=$(_ec2_pick_ip "$line" "$public") || return
  ssh "$@" "${user:+$user@}$ip"
}
