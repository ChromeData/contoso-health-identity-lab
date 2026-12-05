# =============================================================================
# lab/scim-endpoint/Dockerfile
# -----------------------------------------------------------------------------
# Microsoft's SCIM reference code (AzureAD/SCIMReferenceCode, MIT licence),
# pinned to one commit and checked by SHA-256, retargeted from
# netcoreapp3.1 (out of support) to .NET 8, with the sample's anonymous
# token issuer (TokenController) removed. ADR 0074.
#
# Nothing from that repository is committed here: the build downloads the
# pinned archive, checks its hash, then applies the edits below.
#
# Build arguments:
#   CONFIGURATION  Release (default): JWT validation is always on (issuer =
#                  Token__TokenIssuer, audience = Token__TokenAudience).
#                  Debug: ONLY for the local smoke test (smoke-test.sh). The
#                  sample's #if DEBUG branch then skips issuer, audience and
#                  lifetime checks. Never push a Debug image.
# =============================================================================

ARG SCIM_COMMIT=d8f1232b758fda1a25a6dd1cc30101299aad51cf
ARG SCIM_SHA256=37641d16a9fb800a8e018c10f52fe2be209fbc4d4d41a9b1f912f6d16c25bc72

FROM mcr.microsoft.com/dotnet/sdk:8.0 AS build
ARG SCIM_COMMIT
ARG SCIM_SHA256
ARG CONFIGURATION=Release
WORKDIR /src
ADD --checksum=sha256:${SCIM_SHA256} https://github.com/AzureAD/SCIMReferenceCode/archive/${SCIM_COMMIT}.tar.gz /src/scim.tar.gz
# ADD --checksum needs BuildKit; the legacy builder may skip it, so the hash
# is checked again here with sha256sum, which fails the build on a mismatch.
RUN echo "${SCIM_SHA256}  scim.tar.gz" | sha256sum -c - \
 && tar xzf scim.tar.gz --strip-components=1 && rm scim.tar.gz \
 # 1. No anonymous token issuer in any image we build.
 && rm Microsoft.SCIM.WebHostSample/Controllers/TokenController.cs \
 # 1b. The sample's OnAuthenticationFailed handler writes the error text to
 #     the body before a status is set, so a bad token got HTTP 200 (found by
 #     smoke-test.sh on 2026-12-05). Without the handler the JWT middleware
 #     answers 401, as Entra and RFC 6750 expect.
 && sed -i '/OnAuthenticationFailed = AuthenticationFailed/d' Microsoft.SCIM.WebHostSample/Startup.cs \
 && ! grep -q 'OnAuthenticationFailed' Microsoft.SCIM.WebHostSample/Startup.cs \
 # 2. Retarget both projects to .NET 8 (netcoreapp3.1 has had no patches since 2022-12).
 && sed -i 's#<TargetFramework>netcoreapp3.1</TargetFramework>#<TargetFramework>net8.0</TargetFramework>#' \
      Microsoft.SCIM.WebHostSample/Microsoft.SCIM.WebHostSample.csproj \
      Microsoft.SystemForCrossDomainIdentityManagement/Microsoft.SCIM.csproj \
 # 3. Packages: drop what the .NET 8 shared framework already has, move the
 #    rest to their .NET 8 line.
 && sed -i \
      -e '/Microsoft.Extensions.DependencyInjection/d' \
      -e '/Microsoft.AspNetCore.Server.Kestrel/d' \
      -e '/Microsoft.AspNetCore.Identity.UI/d' \
      -e '/Microsoft.CodeAnalysis.FxCopAnalyzers/,/<\/PackageReference>/d' \
      -e 's#"System.IdentityModel.Tokens.Jwt" Version="5.6.0"#"System.IdentityModel.Tokens.Jwt" Version="7.1.2"#' \
      -e 's#"Microsoft.AspNetCore.Authentication.JwtBearer" Version="3.1.18"#"Microsoft.AspNetCore.Authentication.JwtBearer" Version="8.0.11"#' \
      -e 's#"Microsoft.AspNetCore.Mvc.NewtonsoftJson" Version="3.1.0"#"Microsoft.AspNetCore.Mvc.NewtonsoftJson" Version="8.0.11"#' \
      Microsoft.SystemForCrossDomainIdentityManagement/Microsoft.SCIM.csproj \
 && dotnet publish Microsoft.SCIM.WebHostSample/Microsoft.SCIM.WebHostSample.csproj \
      -c "${CONFIGURATION}" -o /app --nologo

FROM mcr.microsoft.com/dotnet/aspnet:8.0
WORKDIR /app
COPY --from=build /app .
# Container Apps ingress ends TLS and forwards plain HTTP to this port.
ENV ASPNETCORE_URLS=http://+:8080 \
    ASPNETCORE_ENVIRONMENT=Production
EXPOSE 8080
# The aspnet:8.0 image ships the non-root "app" user (UID 1654).
USER app
ENTRYPOINT ["dotnet", "Microsoft.SCIM.WebHostSample.dll"]
