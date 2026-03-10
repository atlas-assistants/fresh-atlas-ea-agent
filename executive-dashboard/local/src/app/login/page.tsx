import { signIn } from "@/lib/auth";

export default function LoginPage() {
  return (
    <div className="flex items-center justify-center min-h-screen bg-atlas orb-bg">
      <div className="text-center space-y-6 p-8 rounded-2xl border border-white/10 bg-white/5 backdrop-blur-sm max-w-sm w-full">
        <div>
          <h1 className="text-2xl font-semibold text-[#F0EEFF]">
            {process.env.NEXT_PUBLIC_APP_NAME || "Executive Dashboard"}
          </h1>
          <p className="text-sm text-[#F0EEFF]/60 mt-1">
            {process.env.NEXT_PUBLIC_ORG_NAME || "Atlas Assistants"}
          </p>
        </div>
        <form
          action={async () => {
            "use server";
            await signIn("google", { redirectTo: "/" });
          }}
        >
          <button
            type="submit"
            className="w-full px-4 py-3 rounded-lg bg-white/10 hover:bg-white/20 border border-white/10 text-[#F0EEFF] font-medium transition-colors cursor-pointer"
          >
            Sign in with Google
          </button>
        </form>
      </div>
    </div>
  );
}
