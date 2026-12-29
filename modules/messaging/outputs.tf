output "queue_url" {
  value = aws_sqs_queue.jobs.url
}

output "queue_arn" {
  value = aws_sqs_queue.jobs.arn
}

output "dlq_name" {
  value = aws_sqs_queue.dlq.name
}

output "schedule_group_name" {
  value = aws_scheduler_schedule_group.app.name
}

output "scheduler_role_arn" {
  value = aws_iam_role.scheduler.arn
}
