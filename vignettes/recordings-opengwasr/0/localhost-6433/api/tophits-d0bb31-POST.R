structure(list(method = "POST", url = "http://localhost:6433/api/tophits", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:57:52 GMT", 
        server = "uvicorn", location = "/api/jobs/916a3f79", 
        `retry-after` = "2", `x-ogdb-cost-estimate` = "2", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "ae26188f-891b-4713-9735-e8306bd76dac"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"916a3f79\",\"status_url\":\"/api/jobs/916a3f79\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:4238b1fab5764e55915900f7f46ce9d72e97ff07cda4314e159f9a841a396a12\",\"query_hash\":\"sha256:4238b1fab5764e55915900f7f46ce9d72e97ff07cda4314e159f9a841a396a12\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 9.5e-05, 
    starttransfer = 0.01077, total = 0.011006), cache = new.env(parent = emptyenv())), class = "httr2_response")
