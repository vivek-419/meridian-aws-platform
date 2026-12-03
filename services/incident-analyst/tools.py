import os
import time
from typing import Any

import boto3
import httpx

MAX_TOOL_CHARS = 6000


def _truncate(text: str) -> str:
    if len(text) <= MAX_TOOL_CHARS:
        return text
    return text[:MAX_TOOL_CHARS] + "\n...[TRUNCATED]"


def _wrap_untrusted(source: str, content: str) -> str:
    return f"<UNTRUSTED_TELEMETRY source=\"{source}\">\n{_truncate(content)}\n</UNTRUSTED_TELEMETRY>"


def query_logs_insights(log_group: str, query: str, window_minutes: int = 30) -> str:
    client = boto3.client("logs")
    end = int(time.time())
    start = end - (window_minutes * 60)
    qid = client.start_query(
        logGroupName=log_group,
        startTime=start,
        endTime=end,
        queryString=query,
        limit=25,
    )["queryId"]
    for _ in range(10):
        res = client.get_query_results(queryId=qid)
        if res["status"] in ("Complete", "Failed", "Cancelled"):
            return _wrap_untrusted("cloudwatch_logs", str(res.get("results", [])))
        time.sleep(1)
    return _wrap_untrusted("cloudwatch_logs", "Query timed out")


def get_metric_data(namespace: str, metric: str, dimensions: list[dict[str, str]], window_minutes: int = 30) -> str:
    client = boto3.client("cloudwatch")
    end = time.time()
    start = end - (window_minutes * 60)
    resp = client.get_metric_statistics(
        Namespace=namespace,
        MetricName=metric,
        Dimensions=dimensions,
        StartTime=start,
        EndTime=end,
        Period=60,
        Statistics=["Sum", "Average", "Maximum"],
    )
    return _wrap_untrusted("cloudwatch_metrics", str(resp.get("Datapoints", [])))


def query_prometheus(promql: str, window_minutes: int = 15) -> str:
    base = os.getenv("PROMETHEUS_URL", "").rstrip("/")
    if not base:
        return _wrap_untrusted("prometheus", "PROMETHEUS_URL not configured")
    resp = httpx.get(f"{base}/api/v1/query", params={"query": promql}, timeout=5.0)
    return _wrap_untrusted("prometheus", resp.text)


def query_loki(logql: str, window_minutes: int = 15) -> str:
    base = os.getenv("LOKI_URL", "").rstrip("/")
    if not base:
        return _wrap_untrusted("loki", "LOKI_URL not configured")
    resp = httpx.get(f"{base}/loki/api/v1/query", params={"query": logql, "limit": 30}, timeout=5.0)
    return _wrap_untrusted("loki", resp.text)


def describe_ecs_service(name: str) -> str:
    cluster = os.getenv("ECS_CLUSTER", "meridian-cluster")
    resp = boto3.client("ecs").describe_services(cluster=cluster, services=[name])
    services = resp.get("services", [])
    if not services:
        return _wrap_untrusted("ecs", f"Service {name} not found")
    svc = services[0]
    summary = {
        "status": svc.get("status"),
        "desiredCount": svc.get("desiredCount"),
        "runningCount": svc.get("runningCount"),
        "pendingCount": svc.get("pendingCount"),
        "events": [e.get("message") for e in svc.get("events", [])[:5]],
    }
    return _wrap_untrusted("ecs", str(summary))


def list_recent_deployments(window_minutes: int = 60) -> str:
    cd = boto3.client("codedeploy")
    deps = cd.list_deployments(maxResults=5).get("deployments", [])
    return _wrap_untrusted("codedeploy", str(deps))


def get_alarm_history(alarm_name: str) -> str:
    resp = boto3.client("cloudwatch").describe_alarm_history(
        AlarmName=alarm_name,
        HistoryItemType="StateUpdate",
        MaxRecords=5,
    )
    items = [
        {"timestamp": str(i.get("Timestamp")), "summary": i.get("HistorySummary")}
        for i in resp.get("AlarmHistoryItems", [])
    ]
    return _wrap_untrusted("alarm_history", str(items))


TOOL_SPECS = [
    {
        "toolSpec": {
            "name": "query_logs_insights",
            "description": "Read-only CloudWatch Logs Insights query.",
            "inputSchema": {
                "json": {
                    "type": "object",
                    "properties": {
                        "log_group": {"type": "string"},
                        "query": {"type": "string"},
                        "window_minutes": {"type": "integer"},
                    },
                    "required": ["log_group", "query"],
                }
            },
        }
    },
    {
        "toolSpec": {
            "name": "get_metric_data",
            "description": "Read-only CloudWatch metric statistics.",
            "inputSchema": {
                "json": {
                    "type": "object",
                    "properties": {
                        "namespace": {"type": "string"},
                        "metric": {"type": "string"},
                        "dimensions": {"type": "array", "items": {"type": "object"}},
                        "window_minutes": {"type": "integer"},
                    },
                    "required": ["namespace", "metric", "dimensions"],
                }
            },
        }
    },
    {
        "toolSpec": {
            "name": "query_prometheus",
            "description": "Read-only PromQL instant query against Prometheus.",
            "inputSchema": {
                "json": {
                    "type": "object",
                    "properties": {"promql": {"type": "string"}, "window_minutes": {"type": "integer"}},
                    "required": ["promql"],
                }
            },
        }
    },
    {
        "toolSpec": {
            "name": "query_loki",
            "description": "Read-only LogQL query against Loki.",
            "inputSchema": {
                "json": {
                    "type": "object",
                    "properties": {"logql": {"type": "string"}, "window_minutes": {"type": "integer"}},
                    "required": ["logql"],
                }
            },
        }
    },
    {
        "toolSpec": {
            "name": "describe_ecs_service",
            "description": "Read-only ECS service status and recent events.",
            "inputSchema": {
                "json": {
                    "type": "object",
                    "properties": {"name": {"type": "string"}},
                    "required": ["name"],
                }
            },
        }
    },
    {
        "toolSpec": {
            "name": "list_recent_deployments",
            "description": "List recent CodeDeploy deployments.",
            "inputSchema": {
                "json": {
                    "type": "object",
                    "properties": {"window_minutes": {"type": "integer"}},
                }
            },
        }
    },
    {
        "toolSpec": {
            "name": "get_alarm_history",
            "description": "Get recent state transitions for a CloudWatch alarm.",
            "inputSchema": {
                "json": {
                    "type": "object",
                    "properties": {"alarm_name": {"type": "string"}},
                    "required": ["alarm_name"],
                }
            },
        }
    },
]

DISPATCH: dict[str, Any] = {
    "query_logs_insights": query_logs_insights,
    "get_metric_data": get_metric_data,
    "query_prometheus": query_prometheus,
    "query_loki": query_loki,
    "describe_ecs_service": describe_ecs_service,
    "list_recent_deployments": list_recent_deployments,
    "get_alarm_history": get_alarm_history,
}
