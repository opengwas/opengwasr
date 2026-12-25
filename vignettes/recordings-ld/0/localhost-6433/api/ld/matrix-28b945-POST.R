structure(list(method = "POST", url = "http://localhost:6433/api/ld/matrix", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:58:00 GMT", 
        server = "uvicorn", location = "/api/jobs/645e3f3a", 
        `retry-after` = "3", `x-ogdb-cost-estimate` = "1", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "d73c4dc9-f5ae-4e4a-8244-d638e0c6e41a"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"645e3f3a\",\"status_url\":\"/api/jobs/645e3f3a\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:1b811bc5cc6455c6262954e557d217eb715444e3bc365ee47e91b95f8c4d45d8\",\"query_hash\":\"sha256:1b811bc5cc6455c6262954e557d217eb715444e3bc365ee47e91b95f8c4d45d8\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 9.8e-05, 
    starttransfer = 0.009194, total = 0.009456), cache = new.env(parent = emptyenv())), class = "httr2_response")
