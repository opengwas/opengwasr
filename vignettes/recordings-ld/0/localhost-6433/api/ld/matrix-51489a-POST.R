structure(list(method = "POST", url = "http://localhost:6433/api/ld/matrix", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:44:40 GMT", 
        server = "uvicorn", location = "/api/jobs/fc8b1460", 
        `retry-after` = "1", `x-ogdb-cost-estimate` = "1", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "76dea764-9852-4efe-b716-3c719f1a4c96"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"fc8b1460\",\"status_url\":\"/api/jobs/fc8b1460\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:d535ca09dcd2af3ba43ede766bfbe84910a994b73ae73c99ae6772500359bb25\",\"query_hash\":\"sha256:d535ca09dcd2af3ba43ede766bfbe84910a994b73ae73c99ae6772500359bb25\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 0.000181, 
    starttransfer = 0.024349, total = 0.024629), cache = new.env(parent = emptyenv())), class = "httr2_response")
