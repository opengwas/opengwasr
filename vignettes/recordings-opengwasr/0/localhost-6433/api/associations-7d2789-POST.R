structure(list(method = "POST", url = "http://localhost:6433/api/associations", 
    status_code = 400L, headers = structure(list(date = "Wed, 30 Dec 2026 22:27:56 GMT", 
        server = "uvicorn", "content-length" = "397", "content-type" = "application/json", 
        "x-request-id" = "becdd4ac-f0b4-45e1-80ad-9c512ca096c3"), class = "httr2_headers"), 
    body = charToRaw("{\"error\":\"cpra_not_normal\",\"message\":\"`variants` variant '16:53767041:CT:CC' is not a normal CPRA: its alleles share bases; the normal form is '16:53767042:T:C'\",\"errors\":[{\"field\":\"variants\",\"rule\":\"variant '16:53767041:CT:CC' is not a normal CPRA: its alleles share bases; the normal form is '16:53767042:T:C'\",\"type\":\"value_error\"}],\"identifier\":\"16:53767041:CT:CC\",\"trimmed\":\"16:53767042:T:C\"}"), timing = c(redirect = 0, namelookup = 5.9e-05, connect = 0.000455, 
    pretransfer = 0.000554, starttransfer = 0.013482, total = 0.013644
    ), cache = new.env(parent = emptyenv())), class = "httr2_response")
