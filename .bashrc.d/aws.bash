# aws
alias awsenv='export AWS_DEFAULT_PROFILE=$(aws configure list-profiles | peco)'
# saml2aws のアカウント（~/.saml2aws のセクション）を扱う共通関数
#   awslogin / ssm の「-p [name]」によるアカウント選択はここに集約する
_AWS_SAML_CONF=~/.saml2aws
_AWS_NEW_ACCOUNT='+ 新規作成'
_AWS_DEFAULT_REGION=ap-northeast-1
# ~/.saml2aws から <account> の <key> の値を取得
_aws_conf() {
  awk -F' *= *' -v a="[$1]" -v k="$2" '/^\[/{s=($0==a)} s&&$1==k{print $2; exit}' "$_AWS_SAML_CONF"
}
_aws_list_accounts() {
  awk '/^\[/{gsub(/[][]/,""); print}' "$_AWS_SAML_CONF"
}
_aws_has_account() {
  grep -qxF "[$1]" "$_AWS_SAML_CONF"
}
_aws_select_account() {
  { _aws_list_accounts; echo "$_AWS_NEW_ACCOUNT"; } | peco
}
_aws_valid_account_name() {
  case "$1" in
    ''|*[!A-Za-z0-9_-]*) echo "profile 名は英数字・-・_ で指定してください" >&2; return 1 ;;
  esac
}
_aws_prompt_account_name() {
  local name
  printf '新しい profile 名: ' >&2
  read -r name
  echo "$name"
}
# <account> に紐づく AWS profile 名
_aws_profile_of() {
  local profile
  profile=$(_aws_conf "$1" aws_profile)
  [ -z "$profile" ] && { echo "saml2aws のアカウント $1 が見つかりません" >&2; return 1; }
  echo "$profile"
}
# saml2aws でログイン（追加の引数はそのまま saml2aws login に渡す）
_aws_saml_login() {
  local account=$1
  shift
  saml2aws login -a "$account" "$@"
}
# assumed-role の ARN を IAM ロールの ARN に変換して返す
_aws_current_role_arn() {
  aws sts get-caller-identity --profile "$1" --query Arn --output text |
    sed -E 's#^arn:aws:sts::([0-9]+):assumed-role/([^/]+)/.*#arn:aws:iam::\1:role/\2#'
}
# default の IdP 設定を引き継いでアカウントを作成し、ログイン時に選んだロールを保存
_aws_new_account() {
  local name=$1 arn
  _aws_valid_account_name "$name" || return
  _aws_has_account "$name" && { echo "$name は既に存在します" >&2; return 1; }
  saml2aws configure -a "$name" --profile "$name" --skip-prompt \
    --idp-provider "$(_aws_conf default provider)" --url "$(_aws_conf default url)" \
    --username "$(_aws_conf default username)" --mfa "$(_aws_conf default mfa)" || return
  _aws_saml_login "$name" || return
  arn=$(_aws_current_role_arn "$name") || return
  saml2aws configure -a "$name" --role "$arn" --skip-prompt
}
# 引数（なし / -p / -p <name>）からアカウント名を決めて stdout に出力
#   「+ 新規作成」を選んだ場合は $_AWS_NEW_ACCOUNT をそのまま返す（作成は呼び出し側で行う）
_aws_pick_account() {
  local account=default
  if [ "$1" = -p ]; then
    account=${2:-$(_aws_select_account)}
    [ -z "$account" ] && return 1
  fi
  echo "$account"
}
# 引数（なし / -p / -p <name>）からアカウントを決め（必要なら作成し）、ログインして AWS_PROFILE を設定
#   呼び出し側で local -x AWS_PROFILE しておくと、その関数内だけで有効になる
#   有効期限内ならログインはスキップされる。stdout を汚さないよう saml2aws の出力は stderr に流す
_aws_use_account() {
  local account
  account=$(_aws_pick_account "$@") || return
  if [ "$account" = "$_AWS_NEW_ACCOUNT" ]; then
    account=$(_aws_prompt_account_name)
    _aws_new_account "$account" >&2 || return
  fi
  AWS_PROFILE=$(_aws_profile_of "$account") || return
  _aws_saml_login "$account" >&2
}
_aws_region() {
  local region=${AWS_REGION:-$(aws configure get region)}
  echo "${region:-$_AWS_DEFAULT_REGION}"
}
# saml2aws で認証をやり直し、その profile を今の shell の AWS_PROFILE に設定
#   awslogin           : default アカウント
#   awslogin -p        : アカウントを peco で選択（「+ 新規作成」で追加）
#   awslogin -p <name> : 指定したアカウント
awslogin() {
  local account profile
  account=$(_aws_pick_account "$@") || return
  if [ "$account" = "$_AWS_NEW_ACCOUNT" ]; then
    # 作成時のログインで認証済みなので、再認証はしない
    account=$(_aws_prompt_account_name)
    _aws_new_account "$account" || return
    profile=$(_aws_profile_of "$account") || return
  else
    profile=$(_aws_profile_of "$account") || return
    _aws_saml_login "$account" --force || return
  fi
  export AWS_PROFILE=$profile
  echo "AWS_PROFILE=$AWS_PROFILE"
}
