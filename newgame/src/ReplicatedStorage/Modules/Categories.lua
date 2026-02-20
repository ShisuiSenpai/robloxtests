--[[
	Categories.lua
	All word categories and valid answers for the Don't Repeat game
	Phase 1 = Easy categories, Phase 2 = Trickier categories
]]

local Categories = {}

-- Phase 1: Easy Categories
Categories.Phase1 = {
	["Animals"] = {
		"dog", "cat", "elephant", "lion", "tiger", "bear", "wolf", "fox", "rabbit", "deer",
		"horse", "cow", "pig", "sheep", "goat", "chicken", "duck", "goose", "turkey", "eagle",
		"hawk", "owl", "parrot", "penguin", "flamingo", "swan", "crow", "sparrow", "pigeon", "seagull",
		"shark", "whale", "dolphin", "octopus", "jellyfish", "crab", "lobster", "shrimp", "salmon", "tuna",
		"snake", "lizard", "crocodile", "alligator", "turtle", "frog", "toad", "salamander", "gecko", "iguana",
		"monkey", "gorilla", "chimpanzee", "orangutan", "baboon", "lemur", "koala", "kangaroo", "panda", "zebra",
		"giraffe", "hippo", "rhino", "buffalo", "moose", "elk", "antelope", "gazelle", "camel", "llama",
		"sloth", "armadillo", "hedgehog", "porcupine", "beaver", "otter", "seal", "walrus", "bat", "mouse",
		"rat", "hamster", "squirrel", "chipmunk", "raccoon", "skunk", "badger", "weasel", "ferret", "mole",
		"ant", "bee", "wasp", "butterfly", "moth", "dragonfly", "grasshopper", "cricket", "beetle", "ladybug"
	},
	
	["Colors"] = {
		"red", "blue", "green", "yellow", "orange", "purple", "pink", "brown", "black", "white",
		"gray", "grey", "cyan", "magenta", "lime", "teal", "navy", "maroon", "olive", "coral",
		"salmon", "peach", "gold", "silver", "bronze", "copper", "beige", "tan", "cream", "ivory",
		"lavender", "violet", "indigo", "turquoise", "aqua", "mint", "emerald", "jade", "ruby", "sapphire",
		"amber", "crimson", "scarlet", "burgundy", "plum", "mauve", "lilac", "periwinkle", "azure", "cerulean",
		"chartreuse", "khaki", "mustard", "ochre", "rust", "sienna", "umber", "mahogany", "chestnut", "chocolate"
	},
	
	["Fruits"] = {
		"apple", "banana", "orange", "grape", "strawberry", "blueberry", "raspberry", "blackberry", "cherry", "peach",
		"pear", "plum", "apricot", "mango", "pineapple", "watermelon", "cantaloupe", "honeydew", "kiwi", "papaya",
		"coconut", "lemon", "lime", "grapefruit", "tangerine", "clementine", "pomegranate", "fig", "date", "guava",
		"lychee", "dragonfruit", "starfruit", "passion fruit", "jackfruit", "durian", "persimmon", "quince", "kumquat", "cranberry",
		"gooseberry", "mulberry", "elderberry", "acai", "nectarine", "avocado", "tomato", "olive", "plantain", "rhubarb"
	},
	
	["Countries"] = {
		"usa", "united states", "canada", "mexico", "brazil", "argentina", "chile", "peru", "colombia", "venezuela",
		"uk", "united kingdom", "england", "france", "germany", "italy", "spain", "portugal", "netherlands", "belgium",
		"sweden", "norway", "denmark", "finland", "iceland", "ireland", "scotland", "wales", "poland", "russia",
		"china", "japan", "korea", "south korea", "north korea", "india", "pakistan", "bangladesh", "thailand", "vietnam",
		"indonesia", "philippines", "malaysia", "singapore", "australia", "new zealand", "egypt", "south africa", "nigeria", "kenya",
		"morocco", "algeria", "tunisia", "libya", "ethiopia", "ghana", "tanzania", "uganda", "zimbabwe", "botswana",
		"turkey", "greece", "austria", "switzerland", "czech republic", "hungary", "romania", "ukraine", "croatia", "serbia",
		"iran", "iraq", "saudi arabia", "uae", "united arab emirates", "israel", "jordan", "lebanon", "syria", "afghanistan",
		"nepal", "sri lanka", "myanmar", "cambodia", "laos", "mongolia", "taiwan", "hong kong", "cuba", "jamaica"
	}
}

-- Phase 2: Trickier Categories
Categories.Phase2 = {
	["Animals starting with S"] = {
		"snake", "shark", "seal", "spider", "snail", "squid", "salmon", "sardine", "seahorse", "starfish",
		"swan", "swallow", "sparrow", "stork", "seagull", "skunk", "squirrel", "sloth", "sheep", "shrimp",
		"scorpion", "scarab", "salamander", "stingray", "swordfish", "sturgeon", "sole", "scallop", "slug", "silverfish"
	},
	
	["Countries in Europe"] = {
		"france", "germany", "italy", "spain", "portugal", "uk", "united kingdom", "england", "ireland", "scotland",
		"wales", "netherlands", "belgium", "luxembourg", "switzerland", "austria", "poland", "czech republic", "slovakia", "hungary",
		"romania", "bulgaria", "greece", "croatia", "serbia", "slovenia", "bosnia", "montenegro", "albania", "north macedonia",
		"sweden", "norway", "denmark", "finland", "iceland", "estonia", "latvia", "lithuania", "ukraine", "belarus",
		"moldova", "russia", "malta", "cyprus", "monaco", "andorra", "liechtenstein", "san marino", "vatican"
	},
	
	["4-letter fruits"] = {
		"pear", "plum", "lime", "kiwi", "date", "fig"
	},
	
	["Fast food chains"] = {
		"mcdonalds", "burger king", "wendys", "kfc", "taco bell", "subway", "pizza hut", "dominos", "papa johns", "chipotle",
		"five guys", "in n out", "shake shack", "whataburger", "sonic", "arbys", "popeyes", "chick fil a", "dunkin", "starbucks",
		"panera", "panda express", "del taco", "jack in the box", "carls jr", "hardees", "dairy queen", "baskin robbins", "krispy kreme", "tim hortons",
		"little caesars", "jersey mikes", "jimmy johns", "firehouse subs", "wingstop", "buffalo wild wings", "nandos", "el pollo loco", "rallys", "checkers"
	},
	
	["Things in a kitchen"] = {
		"stove", "oven", "microwave", "refrigerator", "fridge", "freezer", "sink", "dishwasher", "toaster", "blender",
		"mixer", "kettle", "coffee maker", "pot", "pan", "skillet", "wok", "baking sheet", "cutting board", "knife",
		"fork", "spoon", "plate", "bowl", "cup", "mug", "glass", "spatula", "ladle", "whisk",
		"colander", "strainer", "grater", "peeler", "can opener", "bottle opener", "rolling pin", "measuring cup", "timer", "apron"
	},
	
	["Sports"] = {
		"soccer", "football", "basketball", "baseball", "tennis", "golf", "hockey", "volleyball", "cricket", "rugby",
		"swimming", "diving", "gymnastics", "wrestling", "boxing", "mma", "karate", "judo", "taekwondo", "fencing",
		"archery", "shooting", "cycling", "running", "marathon", "triathlon", "skiing", "snowboarding", "skating", "surfing",
		"skateboarding", "bowling", "billiards", "darts", "chess", "poker", "badminton", "table tennis", "squash", "lacrosse"
	}
}

-- Get all category names for a phase
function Categories.GetCategoryNames(phase)
	local names = {}
	local categoryTable = phase == 1 and Categories.Phase1 or Categories.Phase2
	for name, _ in pairs(categoryTable) do
		table.insert(names, name)
	end
	return names
end

-- Get valid words for a category
function Categories.GetWords(categoryName)
	if Categories.Phase1[categoryName] then
		return Categories.Phase1[categoryName]
	elseif Categories.Phase2[categoryName] then
		return Categories.Phase2[categoryName]
	end
	return nil
end

-- Check if a word is valid for a category (case-insensitive)
function Categories.IsValidWord(categoryName, word)
	local words = Categories.GetWords(categoryName)
	if not words then return false end
	
	local lowerWord = string.lower(string.gsub(word, "^%s*(.-)%s*$", "%1")) -- trim and lowercase
	
	for _, validWord in ipairs(words) do
		if string.lower(validWord) == lowerWord then
			return true
		end
	end
	return false
end

return Categories
