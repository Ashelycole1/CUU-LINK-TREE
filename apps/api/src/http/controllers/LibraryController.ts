import type { Request, Response, Router } from "express";
import type { AuthService, LibraryDTO, LibraryService } from "@event-tree/core";
import { bearerToken, Controller } from "../Controller";

/**
 * /library: the signed-in person's own saved events and followed hosts.
 *
 * Private by design. Every route resolves the caller from their token and
 * acts only on their own library; no route takes someone else's id, so
 * there is nothing to look up for another person. A sign-in is enough;
 * a host page is not needed. Responses are never cached.
 */
export class LibraryController extends Controller {
  readonly basePath = "/library";

  constructor(
    private readonly auth: AuthService,
    private readonly library: LibraryService,
  ) {
    super();
  }

  protected register(router: Router): void {
    router.get("/", this.handle(this.get));
    router.put("/saved/:eventId", this.handle(this.save));
    router.delete("/saved/:eventId", this.handle(this.unsave));
    router.put("/following/:username", this.handle(this.follow));
    router.delete("/following/:username", this.handle(this.unfollow));
    router.post("/import", this.handle(this.import));
  }

  private async owner(req: Request): Promise<string> {
    return (await this.auth.identify(bearerToken(req))).id;
  }

  private send(res: Response, body: LibraryDTO) {
    res.set("Cache-Control", "private, no-store").json(body);
  }

  private async get(req: Request, res: Response) {
    this.send(res, await this.library.get(await this.owner(req)));
  }

  private async save(req: Request, res: Response) {
    this.send(res, await this.library.save(await this.owner(req), this.param(req, "eventId")));
  }

  private async unsave(req: Request, res: Response) {
    this.send(res, await this.library.unsave(await this.owner(req), this.param(req, "eventId")));
  }

  private async follow(req: Request, res: Response) {
    this.send(res, await this.library.follow(await this.owner(req), this.param(req, "username")));
  }

  private async unfollow(req: Request, res: Response) {
    this.send(res, await this.library.unfollow(await this.owner(req), this.param(req, "username")));
  }

  private async import(req: Request, res: Response) {
    this.send(res, await this.library.import(await this.owner(req), req.body ?? {}));
  }
}
