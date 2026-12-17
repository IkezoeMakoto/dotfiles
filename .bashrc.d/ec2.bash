# EC2 インスタンスを「Name タグ / 状態 / プライベート IP / パブリック IP」で一覧表示（aws.bash の関数を使う）
#   terminated・shutting-down（削除済み・削除中）は除く
#   ec2ls           : saml2aws の default アカウント
#   ec2ls -p        : アカウントを peco で選択（「+ 新規作成」で追加）
#   ec2ls -p <name> : 指定したアカウント
_EC2_LIST_STATES=pending,running,stopping,stopped
_ec2_list() {
  aws ec2 describe-instances --region "$1" --filters "Name=instance-state-name,Values=$_EC2_LIST_STATES" \
    --query 'Reservations[].Instances[].[Tags[?Key==`Name`]|[0].Value, State.Name, PrivateIpAddress, PublicIpAddress]' \
    --output text | sort | column -t -s $'\t'
}
ec2ls() {
  local -x AWS_PROFILE
  _aws_use_account "$@" || return
  _ec2_list "$(_aws_region)"
}
# ec2ls の一覧から peco で選んだインスタンスのプライベート IP に ssh
alias ec2ssh='ssh $(ec2ls | peco | awk "{print \$(NF-1)}")'
