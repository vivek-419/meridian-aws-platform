import argparse
import boto3


def find_idle_resources(ec2_client=None, delete: bool = False) -> dict:
    ec2 = ec2_client or boto3.client("ec2")
    volumes = [
        v["VolumeId"]
        for v in ec2.describe_volumes(Filters=[{"Name": "status", "Values": ["available"]}]).get("Volumes", [])
    ]
    eips = [
        a["AllocationId"]
        for a in ec2.describe_addresses().get("Addresses", [])
        if "AssociationId" not in a
    ]
    if delete:
        for vid in volumes:
            ec2.delete_volume(VolumeId=vid)
        for alloc in eips:
            ec2.release_address(AllocationId=alloc)
    return {"unattached_volumes": volumes, "unused_eips": eips, "dry_run": not delete}


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--apply", action="store_true", help="Actually delete idle resources (default dry-run)")
    args = parser.parse_args()
    print(find_idle_resources(delete=args.apply))
