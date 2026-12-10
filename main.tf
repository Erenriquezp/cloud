provider "aws" {
    region = "us-east-1"  
}

resource "aws_security_group" "elb_sg" {
    name = "elb-sg"
    vpc_id = "vpc-0a144b21b34dcee32"  
}

resource "aws_security_group" "ec2_sg" {
    name = "ec2-sg"
    vpc_id = "vpc-0a144b21b34dcee32"  
}

resource "aws_security_group" "efs_sg" {
    name = "efs-sg"
    vpc_id = "vpc-0a144b21b34dcee32"  
}

resource "aws_vpc_security_group_ingress_rule" "elb_http" {
    security_group_id = aws_security_group.elb_sg.id
    ip_protocol = "tcp"
    from_port = 80
    to_port = 80
    cidr_ipv4 = "0.0.0.0/0"  
}

resource "aws_vpc_security_group_egress_rule" "elb_ec2" {
    security_group_id = aws_security_group.elb_sg.id
    ip_protocol = "tcp"
    from_port = 80
    to_port = 80
    referenced_security_group_id = aws_security_group.ec2_sg.id  
}

resource "aws_vpc_security_group_ingress_rule" "ec2_http" {
    security_group_id = aws_security_group.ec2_sg.id
    ip_protocol = "tcp"
    from_port = 80
    to_port = 80
    referenced_security_group_id = aws_security_group.elb_sg.id  
}

resource "aws_vpc_security_group_ingress_rule" "ec2_ssh" {
  security_group_id = aws_security_group.ec2_sg.id
  ip_protocol       = "tcp"
  from_port         = 22
  to_port           = 22
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_egress_rule" "ec2_all" {
    security_group_id = aws_security_group.ec2_sg.id
    ip_protocol = "-1"
    cidr_ipv4 = "0.0.0.0/0"  
}

resource "aws_vpc_security_group_ingress_rule" "efs_nfs" {
    security_group_id = aws_security_group.efs_sg.id
    ip_protocol = "tcp"
    from_port = 2049
    to_port = 2049
    referenced_security_group_id = aws_security_group.ec2_sg.id  
}

resource "aws_efs_file_system" "efs" {
    creation_token = "efs_web"

    tags = {
      Name = "efs-web"
    }  
}

resource "aws_efs_mount_target" "efs" {
    count = 3
    file_system_id = aws_efs_file_system.efs.id
    subnet_id = ["subnet-01b835fdf86fa0b0d", "subnet-0bf3dd32beb63d589", "subnet-0efbd37e14eae4a12"][count.index]
    security_groups = [ aws_security_group.efs_sg.id ]
}

resource "aws_instance" "instancias" {
    count = 3
    ami = "ami-0f9601fd6d013c5fe"
    instance_type = "t2.micro"
    key_name = "mi-primera-llaves-ee"
    subnet_id = ["subnet-01b835fdf86fa0b0d", "subnet-0bf3dd32beb63d589", "subnet-0efbd37e14eae4a12"][count.index]
    vpc_security_group_ids = [ aws_security_group.ec2_sg.id ]
    depends_on = [ aws_efs_mount_target.efs ]
    user_data = <<-EOT
        #!/bin/bash
        dnf install -y httpd amazon-efs-utils
        until mount -t efs -o tls ${aws_efs_file_system.efs.id}:/ /var/www/html; do sleep 10; done
        echo ${filebase64("index.html")} | base64 -d > /var/www/html/index.html
        echo "Instancia ${count.index + 1}: $(hostname)" > /var/www/html/instancia-${count.index + 1}.txt
        systemctl enable --now httpd
    EOT

    tags = {
      Name = "web-${count.index + 1}"
    }
}

resource "aws_lb" "alb" {
    name = "alb-web"
    load_balancer_type = "application"
    security_groups = [ aws_security_group.elb_sg.id ]
    subnets = ["subnet-01b835fdf86fa0b0d", "subnet-0bf3dd32beb63d589", "subnet-0efbd37e14eae4a12"]  
}

resource "aws_lb_target_group" "tg" {
    name = "tg-web"
    port = 80
    protocol = "HTTP"
    vpc_id = "vpc-0a144b21b34dcee32"

    health_check {
      path = "/"
    }
}

resource "aws_lb_target_group_attachment" "registro" {
    count = 3
    target_group_arn = aws_lb_target_group.tg.arn
    target_id = aws_instance.instancias[count.index].id
    port = 80  
}

resource "aws_lb_listener" "listener" {
    load_balancer_arn = aws_lb.alb.arn
    port = 80
    protocol = "HTTP"

    default_action {
      type = "forward"
      target_group_arn = aws_lb_target_group.tg.arn
    }  
}

// test