# Issues I hit

Problems from building this, with what was really wrong and what I changed. The long ones have their own [postmortems](postmortems/).

## 1. The rollback worked, and the app stayed broken
I shipped a bad release on purpose to watch ECS roll it back. It did, and every save kept failing: the release's migration had already renamed a database column, and a rollback only covers code.

Then I couldn't ship a fix either. Every deploy starts with a migration, and Knex refused to run one: the database listed a migration file that only existed in the *broken* image. I had to run the broken image to undo its own damage. **13 minutes of failed saves, with every health check green.** → [Postmortem 1](postmortems/001-rollback-left-schema-broken.md)

## 2. My deploy script would have redeployed the bad version
`deploy.sh` asked Terraform which version was live, so it could keep it running during the migration. After the rollback, ECS was running `bd93384`, but Terraform said `bad-release`, because that's what it had last *tried* to deploy.

**Fix:** the script asks ECS what's running. Also, [ADR 0007](decisions/0007-terraform-owns-deploys.md) used to claim Terraform always knows the truth. It doesn't after a rollback.

## 3. AWS wouldn't let me use CloudFront
```
AccessDenied: Your account must be verified before you can add new CloudFront resources.
```
The whole HTTPS plan depended on it: I don't own a domain, so I can't get a certificate for the load balancer, and CloudFront includes one. The only fix was a support ticket.

**Fix:** API Gateway with a VPC link, which also gives free HTTPS. It turned out better, because the load balancer could become private. → [ADR 0009](decisions/0009-https-api-gateway.md)

## 4. My security check said port 80 was open on everything
I wrote a test to prove that nothing but the API was reachable from the internet. It reported port 80 **open** on every container, which the security groups should have made impossible.

Before changing any firewall rules, I ran it against `203.0.113.1`, an address reserved for documentation that no real machine can have. That was "open" too. Something on my own network accepts every port 80 connection before it ever leaves for AWS.

**Fix:** the [smoke test](../scripts/smoke-test.sh) now needs a real HTTP reply, not just a connection.

## 5. I thought RDS refused unencrypted connections
I'd written a code comment saying RDS for MySQL 8.4 rejects plaintext. When I checked the live database, `require_secure_transport` was **OFF**. The app did use TLS, but only because I'd configured it to; nothing made it.

**Fix:** a parameter group that turns it on. It needed a reboot, so I did that under traffic and made it a [drill](postmortems/002-database-reboot.md).

## 6. Terraform blamed my backend when I'd just been logged out
```
Error: No valid credential sources found
```
The message came from the S3 state backend, which makes it look like a problem with the bucket or its setup. My `aws login` session had simply expired.

**Fix:** [common.sh](../scripts/common.sh) checks the login first and says "Run: aws login".

## 7. `terraform plan` passed, then `apply` failed, twice
- **An apostrophe.** A security group description said "API Gateway's VPC link". AWS doesn't allow `'` there.
- **7 days of backups.** `FreeTierRestrictionError`: my free-plan account can only keep 1.

Both got through `validate` and `plan`, because neither asks AWS whether a value is allowed. A clean plan means the configuration makes sense, not that AWS will accept it.

## 8. Docker couldn't read my Desktop folder
```
mkdir /host_mnt/Users/personal/Desktop: operation not permitted
```
The project is in `~/Desktop`, which macOS protects, so Docker Desktop couldn't mount the nginx config from it.

**Fix:** the config is copied in when the image is built, chosen by a build argument. That's also closer to AWS, where there's nothing to mount from.

## 9. I had the private network backwards
I thought the app reached the private database *through a NAT gateway*, set up in the security groups. Neither is right:
- Everything inside a VPC can already route to everything else in it. The **security group** decides who may connect.
- A NAT gateway is for going *out* to the internet. The database never does, and the containers have public addresses, so this project doesn't have one.

## 10. The "cheap" alternative to NAT costs more
The usual advice is to swap a $41/month NAT gateway for VPC endpoints. This app would need five, in two zones, at $0.013 an hour each: **$95/month**. → [ADR 0003](decisions/0003-networking-no-nat.md)
