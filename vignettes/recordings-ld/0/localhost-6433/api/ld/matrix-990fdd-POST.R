structure(list(method = "POST", url = "http://localhost:6433/api/ld/matrix", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:57:11 GMT", 
        server = "uvicorn", location = "/api/jobs/cca5648e", 
        `retry-after` = "2", `x-ogdb-cost-estimate` = "1", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "2ddd55eb-2a49-4a7d-9760-1c0a8a7fe9d8"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"cca5648e\",\"status_url\":\"/api/jobs/cca5648e\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:8d3b6b3250491c7e76e2b2d089883c94cd9efeb6e0a6e83005d21c379fec4c1b\",\"query_hash\":\"sha256:8d3b6b3250491c7e76e2b2d089883c94cd9efeb6e0a6e83005d21c379fec4c1b\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 7.9e-05, 
    starttransfer = 0.010334, total = 0.010601), cache = new.env(parent = emptyenv())), class = "httr2_response")
