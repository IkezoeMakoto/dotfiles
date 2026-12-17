# SSM 接続可能なインスタンスを選んで Session Manager で接続（aws.bash の関数を使う）
#   ssm           : saml2aws の default アカウントで接続
#   ssm -p        : アカウントを peco で選択（「+ 新規作成」で追加）
#   ssm -p <name> : 指定したアカウントで接続
#   ssm -u <user> : 接続後に <user> で bash を起動（-p と併用可。ssm-user に sudo 権限が必要）
_SSM_USAGE='使い方: ssm [-p [name]] [-u user]'
_ssm_online_instance_ids() {
  aws ssm describe-instance-information --region "$1" \
    --filters Key=PingStatus,Values=Online \
    --query 'InstanceInformationList[].InstanceId' --output text | tr -s '[:space:]' ',' | sed 's/,$//'
}
_ssm_select_instance() {
  local region=$1 ids=$2 line
  line=$(aws ec2 describe-instances --region "$region" --filters "Name=instance-id,Values=$ids" \
    --query 'Reservations[].Instances[].[InstanceId, Tags[?Key==`Name`]|[0].Value, PrivateIpAddress]' \
    --output text | sort -t $'\t' -k2 | column -t -s $'\t' | peco) || return
  echo "$line" | awk '{print $1}'
}
_ssm_valid_user() {
  case "$1" in
    ''|-*|*[!A-Za-z0-9._-]*) echo "ユーザー名は英数字・.・-・_ で指定してください" >&2; return 1 ;;
  esac
}
# <user> 指定時は AWS-StartInteractiveCommand で「sudo -iu <user> bash」を実行する
_ssm_start_session() {
  local region=$1 id=$2 user=$3
  if [ -z "$user" ]; then
    aws ssm start-session --region "$region" --target "$id"
    return
  fi
  aws ssm start-session --region "$region" --target "$id" \
    --document-name AWS-StartInteractiveCommand \
    --parameters "{\"command\":[\"sudo -iu $user bash\"]}"
}
ssm() {
  local region ids id user account_args=()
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
      *) echo "$_SSM_USAGE" >&2; return 1 ;;
    esac
    shift
  done
  _aws_use_account "${account_args[@]}" || return
  region=$(_aws_region)
  ids=$(_ssm_online_instance_ids "$region") || return
  [ -z "$ids" ] && { echo "接続可能なインスタンスがありません ($region)"; return 1; }
  id=$(_ssm_select_instance "$region" "$ids") || return
  [ -n "$id" ] && _ssm_start_session "$region" "$id" "$user"
}
