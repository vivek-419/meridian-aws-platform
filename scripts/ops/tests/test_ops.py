import boto3
import pytest
from moto import mock_aws

import idle_cleanup
import sg_audit


@mock_aws
def test_sg_audit_flags_ssh_open():
    ec2 = boto3.client("ec2", region_name="us-east-1")
    vpc_id = ec2.create_vpc(CidrBlock="10.0.0.0/16")["Vpc"]["VpcId"]
    sg_id = ec2.create_security_group(GroupName="bad-ssh", Description="bad", VpcId=vpc_id)["GroupId"]
    ec2.authorize_security_group_ingress(
        GroupId=sg_id,
        IpPermissions=[{"IpProtocol": "tcp", "FromPort": 22, "ToPort": 22, "IpRanges": [{"CidrIp": "0.0.0.0/0"}]}],
    )
    findings = sg_audit.find_noncompliant_sgs(ec2)
    assert any(f["group_id"] == sg_id and f["from_port"] == 22 for f in findings)


@mock_aws
def test_idle_cleanup_dry_run():
    ec2 = boto3.client("ec2", region_name="us-east-1")
    vol_id = ec2.create_volume(AvailabilityZone="us-east-1a", Size=10)["VolumeId"]
    alloc_id = ec2.allocate_address(Domain="vpc")["AllocationId"]
    res = idle_cleanup.find_idle_resources(ec2, delete=False)
    assert res["dry_run"] is True
    assert vol_id in res["unattached_volumes"]
    assert alloc_id in res["unused_eips"]
