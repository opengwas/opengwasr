structure(list(method = "POST", url = "http://localhost:6433/api/ld/matrix", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:57:09 GMT", 
        server = "uvicorn", location = "/api/jobs/46d770b3", 
        `retry-after` = "1", `x-ogdb-cost-estimate` = "1", `content-length` = "396", 
        `content-type` = "application/json", `x-request-id` = "5b06890c-b6fe-4fdf-89b3-dcfe88f754a0"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"46d770b3\",\"status_url\":\"/api/jobs/46d770b3\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:d535ca09dcd2af3ba43ede766bfbe84910a994b73ae73c99ae6772500359bb25\",\"query_hash\":\"sha256:d535ca09dcd2af3ba43ede766bfbe84910a994b73ae73c99ae6772500359bb25\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 0.00011, 
    starttransfer = 0.012089, total = 0.012148), cache = new.env(parent = emptyenv())), class = "httr2_response")
