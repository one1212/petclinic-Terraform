output "app" {
  value = {
    instance_id = aws_instance.app.id
    public_ip   = aws_instance.app.public_ip
    url         = "http://${aws_instance.app.public_ip}:${var.app_port}"
    ssm_command = "aws ssm start-session --target ${aws_instance.app.id} --region ${data.aws_region.current.region}"
  }
}

output "sg" {
  value = {
    id   = aws_security_group.web.id
    name = aws_security_group.web.name
  }
}

output "iam" {
  value = {
    role             = aws_iam_role.ec2_ssm.name
    instance_profile = aws_iam_instance_profile.ec2_ssm.name
  }
}
