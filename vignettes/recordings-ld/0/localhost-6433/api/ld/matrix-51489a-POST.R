structure(list(method = "POST", url = "http://localhost:6433/api/ld/matrix", 
    status_code = 202L, headers = structure(list(date = "Mon, 21 Dec 2026 22:20:58 GMT", 
        server = "uvicorn", location = "/api/jobs/23776f5a", 
        `retry-after` = "1", `x-ogdb-cost-estimate` = "1", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "98a4f3dd"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"23776f5a\",\"status_url\":\"/api/jobs/23776f5a\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:d535ca09dcd2af3ba43ede766bfbe84910a994b73ae73c99ae6772500359bb25\",\"query_hash\":\"sha256:d535ca09dcd2af3ba43ede766bfbe84910a994b73ae73c99ae6772500359bb25\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 0.000166, 
    starttransfer = 0.012087, total = 0.012264), cache = new.env(parent = emptyenv())), class = "httr2_response")
