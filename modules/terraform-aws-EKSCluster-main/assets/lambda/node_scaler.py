import json
import os

import boto3


def handler(event, context):
    asg_name = event.get("autoscaling_group_name")
    desired_capacity = int(event.get("desired_capacity", 0))
    min_size = int(event.get("min_size", desired_capacity))
    max_size = int(event.get("max_size", desired_capacity))

    if not asg_name:
        raise ValueError("autoscaling_group_name must be provided")

    autoscaling = boto3.client("autoscaling")
    autoscaling.update_auto_scaling_group(
        AutoScalingGroupName=asg_name,
        DesiredCapacity=desired_capacity,
        MinSize=min_size,
        MaxSize=max_size,
    )

    return {
        "statusCode": 200,
        "body": json.dumps(
            {
                "autoscaling_group_name": asg_name,
                "desired_capacity": desired_capacity,
                "min_size": min_size,
                "max_size": max_size,
            }
        ),
    }
