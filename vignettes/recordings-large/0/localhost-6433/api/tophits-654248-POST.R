structure(list(method = "POST", url = "http://localhost:6433/api/tophits", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:45:02 GMT", 
        server = "uvicorn", location = "/api/jobs/10168ce2", 
        `retry-after` = "5", `x-ogdb-cost-estimate` = "4", `content-length` = "396", 
        `content-type` = "application/json", `x-request-id` = "2d07cc20-830a-4380-a140-22c7cc515e7a"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"10168ce2\",\"status_url\":\"/api/jobs/10168ce2\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:0979e4d0948c752d21e475aefa56236693fb67c23c4fec9077d93a36d95a8b48\",\"query_hash\":\"sha256:0979e4d0948c752d21e475aefa56236693fb67c23c4fec9077d93a36d95a8b48\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 0.000137, 
    starttransfer = 0.016703, total = 0.01691), cache = new.env(parent = emptyenv())), class = "httr2_response")
