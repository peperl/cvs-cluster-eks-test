{
    "Version": "2012-10-17",
    "Statement": [
        {
            "Effect": "Allow",
            "Principal": {
                "Federated": "${principal_arn}"
            },
            "Action": "sts:AssumeRoleWithWebIdentity",
            "Condition": {
                "StringEquals": {
                    "token.actions.githubusercontent.com:aud": "sts.amazonaws.com"
                },
                "ForAnyValue:StringLike":
                    ${jsonencode({
                        "token.actions.githubusercontent.com:sub": [for repo in app_repositories : "repo:oneTakeda/${repo}:*"],
                    })}
            }
        }
    ]
}