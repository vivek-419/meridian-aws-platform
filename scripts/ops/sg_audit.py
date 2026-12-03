import boto3

ALLOWED_PUBLIC_PORTS = {80, 443}


def find_noncompliant_sgs(ec2_client=None) -> list[dict]:
    ec2 = ec2_client or boto3.client("ec2")
    findings = []
    for sg in ec2.describe_security_groups().get("SecurityGroups", []):
        for perm in sg.get("IpPermissions", []):
            from_p = perm.get("FromPort")
            to_p = perm.get("ToPort")
            for ip_range in perm.get("IpRanges", []):
                if ip_range.get("CidrIp") == "0.0.0.0/0":
                    if from_p not in ALLOWED_PUBLIC_PORTS or to_p not in ALLOWED_PUBLIC_PORTS:
                        findings.append(
                            {
                                "group_id": sg["GroupId"],
                                "group_name": sg.get("GroupName"),
                                "from_port": from_p,
                                "to_port": to_p,
                            }
                        )
    return findings


if __name__ == "__main__":
    print(find_noncompliant_sgs())
