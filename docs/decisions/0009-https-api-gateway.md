# 0009: HTTPS through API Gateway, with a private load balancer

**Status:** accepted (replaces CloudFront, which AWS refused to create)

## Context
The usual setup is an ACM certificate on a public ALB. ACM only issues certificates for a domain you control. It can't issue one for the ALB's own `*.elb.amazonaws.com` name. I don't own a domain, and AWS credits usually don't pay for one.

My first answer was CloudFront, which includes a free certificate. `terraform apply` failed: AWS doesn't let unverified accounts create CloudFront distributions until Support clears them ([issue 3](../ISSUES.md)).

## Decision
An API Gateway **HTTP API** in front, connected to the ALB through a **VPC link**. The ALB becomes **internal**.

## Why it's better than what it replaced
- Free HTTPS on an `*.execute-api.amazonaws.com` address. There's no port 80 to redirect, because API Gateway doesn't listen on it.
- **Nothing in the VPC accepts connections from the internet.** With CloudFront, the ALB still had a public address, protected only by a list of CloudFront's IP ranges that anyone's distribution would pass.
- Two fewer public IPv4 addresses to pay for.
- Built-in rate limiting, so a stranger with a script can't run up the bill.

## Cost of this choice
- **The hop from API Gateway to the ALB is plain HTTP**, inside the VPC. With a domain, I'd add a certificate to the ALB and encrypt that hop too.
- Hard limits: 30 seconds per request and 10 MB per body. Fine here, not for file uploads.
- No CDN, so static files are served from Mumbai every time.
- Priced per request, so at high traffic a public ALB with its own certificate is cheaper.
