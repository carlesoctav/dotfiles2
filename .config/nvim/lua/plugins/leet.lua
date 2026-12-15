return {
	{
		"carlesoctav/leetcode.nvim",
		opts = {
			lang = "python3",
			cookie_db = "~/.config/zen/default/cookies.sqlite",
			plugins = { non_standalone = true },
			picker = { provider = "mini-picker" },
			storage = {
				home = "/home/carlesoctav/personal/proof-by-ac/leetcode/python",
				cache = vim.fn.stdpath("cache") .. "/leetcode",
			},
			providers = {
				leetgpu = {
					lang = "jax",
					accelerator = "TPU v5e",
					token_db = "~/.config/zen/default/storage/default/https+++leetgpu.com/ls/data.sqlite",
					storage = {
						home = "/home/carlesoctav/personal/proof-by-ac/leetgpu",
						cache = vim.fn.stdpath("cache") .. "/leetgpu",
					},
				},
			},
			injector = {
				["cpp"] = {
					before = { "#include <bits/stdc++.h>", "using namespace std;" },
					after = "int main() {}",
				},
				["python3"] = {
					before = "from typing import *",
				},
				["java"] = {
					before = "import java.util.*;",
				},
				["golang"] = {
					before = "package main",
				},
			},
		},
	},
	{
		"FrancescoDerme/tuna.nvim",
		opts = {
			downloaded_files_extension = "py",
			scratch = { extension = "py" },
			downloaded_problems_path = "/home/carlesoctav/personal/proof-by-ac/cp/$(JUDGE)/$(PROBLEM)/main.$(FEXT)",
			downloaded_contests_directory = "/home/carlesoctav/personal/proof-by-ac/cp/$(JUDGE)/$(CONTEST)",
			downloaded_contests_problems_path = "$(PROBLEM)/main.$(FEXT)",
			compile_command = {
				cpp = { exec = "g++", args = { "-std=c++20", "-O2", "-Wall", "$(FNAME)", "-o", "$(FNOEXT)" } },
			},
			runner_ui = { interface = "split" },
			keymaps = { preset = "<leader>t" },
		},
	},
}
