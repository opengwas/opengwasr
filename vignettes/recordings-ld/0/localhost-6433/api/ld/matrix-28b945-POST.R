structure(list(method = "POST", url = "http://localhost:6433/api/ld/matrix", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:45:15 GMT", 
        server = "uvicorn", location = "/api/jobs/02da8d33", 
        `retry-after` = "2", `x-ogdb-cost-estimate` = "1", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "59bc2c67-207f-4f86-9724-268815ea7519"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"02da8d33\",\"status_url\":\"/api/jobs/02da8d33\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:1b811bc5cc6455c6262954e557d217eb715444e3bc365ee47e91b95f8c4d45d8\",\"query_hash\":\"sha256:1b811bc5cc6455c6262954e557d217eb715444e3bc365ee47e91b95f8c4d45d8\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 0.00013, 
    starttransfer = 0.025893, total = 0.026022), cache = new.env(parent = emptyenv())), class = "httr2_response")
