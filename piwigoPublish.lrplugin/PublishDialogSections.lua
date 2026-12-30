--[[

	PublishDialogSections.lua

	Publish Dialog Sections for Piwigo-LRC-Publish-Service

    Copyright (C) 2024 Fiona Boston <fiona@fbphotography.uk>.

    This file is part of PiwigoPublish

    This program is free software: you can redistribute it and/or modify
    it under the terms of the GNU General Public License as published by
    the Free Software Foundation; either version 3 of the License, or
    (at your option) any later version.

    This program is distributed in the hope that it will be useful,
    but WITHOUT ANY WARRANTY; without even the implied warranty of
    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
    GNU General Public License for more details.

    You should have received a copy of the GNU General Public License
    along with this program.  If not, see <http://www.gnu.org/licenses/>.
]]

require "UIHelpers"

PublishDialogSections = {}

-- *************************************************
function PublishDialogSections.startDialog(propertyTable)
	log:info('PublishDialogSections.startDialog')
	if not propertyTable.LR_editingExistingPublishConnection then
		propertyTable.userName = nil
		propertyTable.userPW = nil
		propertyTable.host = nil
		propertyTable.PWP_apiKey = nil
		-- #75: a new service starts with an API key; user name and password stay one click away
		propertyTable.PWP_authMode = "apikey"
		propertyTable.Connected = false
		propertyTable.ConCheck = true
		propertyTable.ConStatus = LOC "$$$/Piwigo/PiwigoAPI/NotConnected=Not Connected"
	end
	propertyTable.ServerPluginStatus = propertyTable.ServerPluginStatus or LOC "$$$/Piwigo/PiwigoAPI/ServerPluginUnknown=Server plugin: unknown"
	-- Store the last saved connection details
	propertyTable.savedHost = propertyTable.host or ""
	propertyTable.savedUsername = propertyTable.userName or ""
	propertyTable.unsavedConnectionChanges = false
	-- #75: a service saved before the choice existed shows the mode it has been working with
	propertyTable.PWP_authMode = PiwigoAPI.authMode(propertyTable)
	-- the stored key is "ID:secret"; the dialog has one field for each (not stored themselves)
	propertyTable.apiKeyId, propertyTable.apiKeySecret = PiwigoAPI.splitApiKey(propertyTable.PWP_apiKey)
	local function apiKeyFieldsChanged()
		-- a whole key ("ID:secret") pasted in one field goes to both; an empty part leaves the
		-- other field as it is
		local typedId = PiwigoAPI.cleanApiKey(propertyTable.apiKeyId)
		local typedSecret = PiwigoAPI.cleanApiKey(propertyTable.apiKeySecret)
		if string.find(typedId, ":", 1, true) then
			local pastedId, pastedSecret = PiwigoAPI.splitApiKey(typedId)
			if pastedSecret ~= "" then
				propertyTable.apiKeySecret = pastedSecret
			end
			propertyTable.apiKeyId = pastedId
		elseif string.find(typedSecret, ":", 1, true) then
			local pastedId, pastedSecret = PiwigoAPI.splitApiKey(typedSecret)
			if pastedId ~= "" then
				propertyTable.apiKeyId = pastedId
			end
			propertyTable.apiKeySecret = pastedSecret
		end
		propertyTable.PWP_apiKey = PiwigoAPI.joinApiKey(propertyTable.apiKeyId, propertyTable.apiKeySecret)
	end
	propertyTable:addObserver('apiKeyId', apiKeyFieldsChanged)
	propertyTable:addObserver('apiKeySecret', apiKeyFieldsChanged)

	propertyTable:addObserver('host', PiwigoAPI.ConnectionChange)
	propertyTable:addObserver('PWP_authMode', PiwigoAPI.ConnectionChange)
	propertyTable:addObserver('userName', PiwigoAPI.ConnectionChange)
	propertyTable:addObserver('userPW', PiwigoAPI.ConnectionChange)
	propertyTable:addObserver('PWP_apiKey', PiwigoAPI.ConnectionChange)

	-- try to login
	LrTasks.startAsyncTask(function()
		local rv = PiwigoAPI.login(propertyTable)
		if rv then
			PiwigoAPI.refreshServerPluginStatus(propertyTable)
		end
	end)
end

-- *************************************************
function PublishDialogSections.endDialog(propertyTable, why)
	log:info('PublishDialogSections.endDialog')

	if why == 'ok' then
		-- User clicked Save - update our saved values
		propertyTable.savedHost = propertyTable.host
		propertyTable.savedUsername = propertyTable.userName
		propertyTable.unsavedConnectionChanges = false
		-- #75: once the chosen mode is known to work, the secret of the other one is not kept
		if propertyTable.Connected then
			if PiwigoAPI.usesApiKey(propertyTable) then
				propertyTable.userPW = ""
			else
				propertyTable.PWP_apiKey = ""
			end
		end
	end
end

-- *************************************************
local function connectionDialog(f, propertyTable, pwInstance)
	local bind = LrView.bind
	local share = LrView.share

	-- #75: which set of fields shows
	local isKeyMode = bind { key = 'PWP_authMode', transform = function(value) return value == "apikey" end }
	local isPasswordMode = bind { key = 'PWP_authMode', transform = function(value) return value ~= "apikey" end }

	-- one button per mode, after the last field to fill in
	local function checkConnectionButton(visible)
		return f:push_button {
			visible = visible,
			title = LOC "$$$/Piwigo/PublishDialogSections/CheckConnection=Check Connection",
			enabled = bind('ConCheck', propertyTable),
			font = "<system/bold>",
			action = function()
				LrTasks.startAsyncTask(function()
					if not PiwigoAPI.login(propertyTable) then
						LrDialogs.message(LOC "$$$/Piwigo/PublishDialogSections/ConnectionNotSuccessful=Connection NOT successful")
					else
						PiwigoAPI.refreshServerPluginStatus(propertyTable, true)
					end
				end)
			end,
		}
	end

	return {
		title = LOC "$$$/Piwigo/PublishDialogSections/PiwigoHostSettings=Piwigo Host Settings",
		bind_to_object = propertyTable,

		-- TOP: icon + version block
		UIHelpers.createPluginHeader(f, share, iconPath, pluginVersion),

		-- PW Host
		f:spacer { height = 1 },
		f:row {
			f:static_text {
				title = "",
				alignment = 'left',
				width_in_chars = 7,
			},

			f:static_text {
				title = LOC "$$$/Piwigo/PublishDialogSections/PiwigoHostColon=Piwigo Host:",
				font = "<system/bold>",
				alignment = 'left',
				-- Width shared by all the labels: the column follows the longest one, whatever the language (#24)
				width = share 'connectionLabelWidth',
			},
			f:edit_field {
				value = bind 'host',
				alignment = 'left',
				width_in_chars = 30,
				validate = function(v, url)
					local sanitizedURL = PiwigoAPI.sanityCheckAndFixURL(url)
					if sanitizedURL == url then
						return true, url, ''
					elseif not (sanitizedURL == nil) then
						LrDialogs.message(LOC "$$$/Piwigo/PublishDialogSections/EnteredUrlAutocorrected=Entered URL was autocorrected to" .. " " .. sanitizedURL)
						return true, sanitizedURL, ''
					end
					return false, url, LOC "$$$/Piwigo/PublishDialogSections/EnteredUrlValid=Entered URL not valid."
				end,
			},
		},

		-- #75: how to sign in
		f:spacer { height = 1 },
		f:row {
			f:static_text {
				title = "",
				alignment = 'left',
				width_in_chars = 7,
			},
			f:static_text {
				title = LOC "$$$/Piwigo/PublishDialogSections/SignInWithColon=Sign in with:",
				font = "<system/bold>",
				alignment = 'left',
				width = share 'connectionLabelWidth',
			},
			f:radio_button {
				title = LOC "$$$/Piwigo/PublishDialogSections/ApiKeyMode=API key (Piwigo 16.1 or later)",
				value = bind 'PWP_authMode',
				checked_value = "apikey",
			},
			f:radio_button {
				title = LOC "$$$/Piwigo/PublishDialogSections/PasswordMode=User name and password",
				value = bind 'PWP_authMode',
				checked_value = "password",
			},
		},

		-- The fields of the two modes share the same place: only those of the chosen mode show.
		-- `visible` is set on every control: on the column alone, both sets were drawn on top of each other
		f:spacer { height = 1 },
		f:view {
			place = 'overlapping',
			fill_horizontal = 1,

			-- API key: the two values Piwigo gives when a key is created
			f:column {
				visible = isKeyMode,
				spacing = f:control_spacing(),
				f:row {
					f:static_text {
						title = "",
						alignment = 'left',
						width_in_chars = 7,
					},
					f:static_text {
						visible = isKeyMode,
						title = LOC "$$$/Piwigo/PublishDialogSections/ApiKeyIdColon=Key ID:",
						font = "<system/bold>",
						alignment = 'left',
						width = share 'connectionLabelWidth',
					},
					f:edit_field {
						visible = isKeyMode,
						value = bind 'apiKeyId',
						-- stored as typed or pasted, without waiting for the field to lose the focus:
						-- Check Connection is often clicked straight after the paste
						immediate = true,
						alignment = 'left',
						width_in_chars = 30,
						tooltip = LOC "$$$/Piwigo/PublishDialogSections/ApiKeyIdTip=The ID of your key, as shown in your Piwigo profile: pkid-...",
					},
					f:push_button {
						visible = isKeyMode,
						title = LOC "$$$/Piwigo/PublishDialogSections/GetApiKey=Get an API key...",
						font = "<system>",
						tooltip = LOC "$$$/Piwigo/PublishDialogSections/GetApiKeyTip=Opens your Piwigo profile in the browser. Sign in, open API Keys, create a key, then copy its ID and its secret into these two fields. Piwigo shows the secret only once.",
						action = function()
							if utils.nilOrEmpty(propertyTable.host) then
								LrDialogs.message(LOC "$$$/Piwigo/PublishDialogSections/EnterHostFirst=Enter the Piwigo Host address first.")
							else
								LrHttp.openUrlInBrowser(PiwigoAPI.profileUrl(propertyTable.host))
							end
						end,
					},
				},
				f:row {
					f:static_text {
						title = "",
						alignment = 'left',
						width_in_chars = 7,
					},
					f:static_text {
						visible = isKeyMode,
						title = LOC "$$$/Piwigo/PublishDialogSections/ApiKeySecretColon=Secret:",
						font = "<system/bold>",
						alignment = 'left',
						width = share 'connectionLabelWidth',
					},
					f:password_field {
						visible = isKeyMode,
						value = bind 'apiKeySecret',
						immediate = true,
						alignment = 'left',
						width_in_chars = 30,
					},
					checkConnectionButton(isKeyMode),
				},
				f:row {
					f:static_text {
						title = "",
						alignment = 'left',
						width_in_chars = 7,
					},
					f:static_text {
						visible = isKeyMode,
						title = LOC "$$$/Piwigo/PublishDialogSections/UserNameColon=User Name:",
						font = "<system/bold>",
						alignment = 'left',
						width = share 'connectionLabelWidth',
					},
					-- never typed in this mode: Piwigo says who the key belongs to
					f:static_text {
						visible = isKeyMode,
						-- until the key has answered, the stored name may be the one a password
						-- connection left: it is kept (it identifies the service) but not shown
						title = bind {
							keys = { 'userName', 'Connected' },
							operation = function(_, values)
								if not values.Connected or utils.nilOrEmpty(values.userName) then
									return LOC "$$$/Piwigo/PublishDialogSections/UserFromKey=(read from the key when connecting)"
								end
								return values.userName
							end,
						},
						alignment = 'left',
						width_in_chars = 30,
					},
				},
			},

			-- User name and password
			f:column {
				visible = isPasswordMode,
				spacing = f:control_spacing(),
				f:row {
					f:static_text {
						title = "",
						alignment = 'left',
						width_in_chars = 7,
					},
					f:static_text {
						visible = isPasswordMode,
						title = LOC "$$$/Piwigo/PublishDialogSections/UserNameColon=User Name:",
						font = "<system/bold>",
						alignment = 'left',
						width = share 'connectionLabelWidth',
					},
					f:edit_field {
						visible = isPasswordMode,
						value = bind 'userName',
						alignment = 'left',
						width_in_chars = 30,
					},
				},
				f:row {
					f:static_text {
						title = "",
						alignment = 'left',
						width_in_chars = 7,
					},
					f:static_text {
						visible = isPasswordMode,
						title = LOC "$$$/Piwigo/PublishDialogSections/PasswordColon=Password:",
						font = "<system/bold>",
						alignment = 'left',
						width = share 'connectionLabelWidth',
					},
					f:password_field {
						visible = isPasswordMode,
						value = bind 'userPW',
						alignment = 'left',
						width_in_chars = 30,
					},
					checkConnectionButton(isPasswordMode),
				},
			},
		},

		-- Status row
		f:spacer { height = 1 },
		f:row {
			f:static_text {
				title = bind 'ConStatus',
				font = "<system/bold>",
				alignment = 'center',
				fill_horizontal = 1,
			},
		},
		f:row {
			f:static_text {
				title = bind 'ServerPluginStatus',
				font = "<system>",
				alignment = 'center',
				fill_horizontal = 1,
			},
		},
	}
end

-- *************************************************
local function prefsDialog(f, propertyTable)
	local bind = LrView.bind
	local share = LrView.share

	return {
		title = LOC "$$$/Piwigo/PublishDialogSections/PiwigoPublishServiceConfiguration=Piwigo-LRC-Publish-Service Configuration and Settings",
		bind_to_object = propertyTable,
		f:group_box {
			title = LOC "$$$/Piwigo/PublishDialogSections/PublishServiceSetUp=Publish Service Set Up",
			font = "<system/bold>",
			fill_horizontal = 1,
			f:spacer { height = 2 },
			f:row {
				f:push_button {
					title = LOC "$$$/Piwigo/PublishDialogSections/ImportAlbums=Import Albums",
					font = "<system>",
					width = share 'buttonwidth',
					enabled = bind('Connected', propertyTable),
					tooltip = LOC "$$$/Piwigo/PublishDialogSections/ClickFetchCurrentAlbum=Click to fetch the current album structure from the Piwigo Host above. Only albums the user has permission to see will be included",
					action = function(button)
						if propertyTable.unsavedConnectionChanges then
							LrDialogs.message(LOC "$$$/Piwigo/PublishDialogSections/UnsavedConnectionChanges=Unsaved Connection Changes",
								LOC "$$$/Piwigo/PublishDialogSections/YouChangedConnectionDetails=You have changed the connection details. Please click 'Save' to save the publish service.",
								"info")
							return
						end
						local result = LrDialogs.confirm(LOC "$$$/Piwigo/PiwigoAPI/ImportPiwigoAlbums=Import Piwigo Albums",
							LOC "$$$/Piwigo/PublishDialogSections/YouSureYouWant=Are you sure you want to import the album structure from Piwigo?\nCollections already linked to an album take its public / private setting (and description, if album descriptions are synchronised) from Piwigo, and become collection sets if the album has sub-albums.",
							LOC "$$$/Piwigo/PublishDialogSections/Import=Import", LOC "$$$/Piwigo/PiwigoAPI/Cancel=Cancel")
						if result == "ok" then
							LrTasks.startAsyncTask(function()
								PiwigoAPI.importAlbums(propertyTable)
							end)
						end
					end,
				},
				-- Descriptions to the right of the buttons wrap (#25)
				UIHelpers.wrappedText(f, {
					title = LOC "$$$/Piwigo/PublishDialogSections/ImportExistingAlbumsFrom=Import existing albums from Piwigo",
					font = "<system>",
					alignment = 'left',
					width = UIHelpers.SIDE_TEXT_WIDTH,
					tooltip = LOC "$$$/Piwigo/PublishDialogSections/ClickFetchCurrentAlbum=Click to fetch the current album structure from the Piwigo Host above. Only albums the user has permission to see will be included",
				}),
			},



			f:spacer { height = 1 },
			f:row {
				f:push_button {
					title = LOC "$$$/Piwigo/PublishDialogSections/CheckLinkPiwigoStructure2=Check and Link Piwigo Structure",
					font = "<system>",
					width = share 'buttonwidth',
					enabled = bind('Connected', propertyTable),
					--enabled = false, -- temporary disabled
					tooltip = LOC "$$$/Piwigo/PublishDialogSections/CheckPiwigoAlbumStructure=Check Piwigo album structure against local collection / set structure",
					action = function(button)
						if propertyTable.unsavedConnectionChanges then
							LrDialogs.message(LOC "$$$/Piwigo/PublishDialogSections/UnsavedConnectionChanges=Unsaved Connection Changes",
								LOC "$$$/Piwigo/PublishDialogSections/YouChangedConnectionDetails=You have changed the connection details. Please click 'Save' to save the publish service.",
								"info")
							return
						end
						-- shows the changes and asks before making any (#57)
						LrTasks.startAsyncTask(function()
							PiwigoAPI.validatePiwigoStructure(propertyTable)
						end)
					end,
				},
				UIHelpers.wrappedText(f, {
					title = LOC "$$$/Piwigo/PublishDialogSections/PiwigoStructureCheckedAgainst=Piwigo structure will be checked against local collection / set structure.\nMissing albums are created and unlinked collections linked, after you confirm",
					font = "<system>",
					alignment = 'left',
					width = UIHelpers.SIDE_TEXT_WIDTH,
					tooltip = LOC "$$$/Piwigo/PublishDialogSections/PiwigoStructureCheckedAgainst2=Piwigo structure will be checked against local collection / set structure. Missing albums are created and unlinked collections linked to the album of the same name. Collections linked to an existing album are never relinked. The changes are shown for confirmation first."
				}),
			},

			f:spacer { height = 1 },
			f:row {
				f:push_button {
					title = LOC "$$$/Piwigo/PublishDialogSections/CloneExistingPublishService2=Clone Existing Publish Service",
					font = "<system>",
					width = share 'buttonwidth',
					enabled = bind('Connected', propertyTable),
					--enabled = false, -- temporary disabled
					tooltip = LOC "$$$/Piwigo/PublishDialogSections/CloneExistingPublishService=Clone existing publish service (collections/sets and links to Piwigo)",
					action = function(button)
						if propertyTable.unsavedConnectionChanges then
							LrDialogs.message(LOC "$$$/Piwigo/PublishDialogSections/UnsavedConnectionChanges=Unsaved Connection Changes",
								LOC "$$$/Piwigo/PublishDialogSections/YouChangedConnectionDetails=You have changed the connection details. Please click 'Save' to save the publish service.",
								"info")
							return
						end
						LrTasks.startAsyncTask(function()
							PWImportService.selectService(propertyTable)
						end)
					end,
				},
				UIHelpers.wrappedText(f, {
					title = LOC "$$$/Piwigo/PublishDialogSections/CollectionSetStructureImages=Collection/Set structure and images of selected Publish Service will be cloned to this one.",
					font = "<system>",
					alignment = 'left',
					width = UIHelpers.SIDE_TEXT_WIDTH,
					tooltip = LOC "$$$/Piwigo/PublishDialogSections/SelectedCollectionSetStructure=Selected Collection/Set structure and images of selected Publish Service will be cloned to this one."
				}),
			},

			f:spacer { height = 1 },

			f:row {
				f:push_button {
					title = LOC "$$$/Piwigo/PiwigoAPI/CreateSpecialCollections=Create Special Collections",
					font = "<system>",
					width = share 'buttonwidth',
					enabled = bind('Connected', propertyTable),
					--enabled = false, -- temporary disabled
					tooltip = LOC "$$$/Piwigo/PublishDialogSections/CreateSpecialPublishCollections=Create special publish collections for publish collection sets, allowing images to be published to Piwigo albums with sub-albums",
					action = function(button)
						if propertyTable.unsavedConnectionChanges then
							LrDialogs.message(LOC "$$$/Piwigo/PublishDialogSections/UnsavedConnectionChanges=Unsaved Connection Changes",
								LOC "$$$/Piwigo/PublishDialogSections/YouChangedConnectionDetails=You have changed the connection details. Please click 'Save' to save the publish service.",
								"info")
							return
						end
						local result = LrDialogs.confirm(LOC "$$$/Piwigo/PiwigoAPI/CreateSpecialCollections=Create Special Collections",
							LOC "$$$/Piwigo/PublishDialogSections/YouSureYouWant3=Are you sure you want to create Special Collections?\nExisting collections may be updated and missing Piwigo albums will be created.",
							LOC "$$$/Piwigo/PublishDialogSections/Create=Create", LOC "$$$/Piwigo/PiwigoAPI/Cancel=Cancel")
						if result == "ok" then
							LrTasks.startAsyncTask(function()
								PiwigoAPI.specialCollections(propertyTable)
							end)
						end
					end,
				},
				UIHelpers.wrappedText(f, {
					title = LOC "$$$/Piwigo/PublishDialogSections/CreateSpecialPublishCollections2=Create special publish collections to allow images to be published to albums with sub-albums on Piwigo",
					alignment = 'left',
					font = "<system>",
					width = UIHelpers.SIDE_TEXT_WIDTH,
					tooltip = LOC "$$$/Piwigo/PublishDialogSections/CreateSpecialCollectionsAllow=Create special collections to allow images to be published to Piwigo albums with sub-albums - which is not natively supported on LrC"
				}),
			},
			f:spacer { height = 1 },

			f:row {
				f:push_button {
					title = LOC "$$$/Piwigo/PublishDialogSections/AlbumSummary=Album Summary\n" .. " ",
					font = "<system>",
					width = share 'buttonwidth',
					enabled = bind('Connected', propertyTable),
					tooltip = LOC "$$$/Piwigo/PublishDialogSections/ShowSummaryAllAlbums=Show a summary of all albums with photo counts (published, modified, new to publish)",
					action = function(button)
						LrTasks.startAsyncTask(function()
							local found, service = PiwigoAPI.getPublishService(propertyTable)
							if not found or not service then
								LrDialogs.message(LOC "$$$/Piwigo/PublishDialogSections/AlbumSummary2=Album Summary",
									LOC "$$$/Piwigo/PublishDialogSections/CouldFindPublishService=Could not find the publish service. Please save the connection first.")
								return
							end

							local summary = utils.buildAlbumSummary(service)
							local allNodes = summary.nodes
							local totals = summary.totals

							if #allNodes == 0 then
								LrDialogs.message(LOC "$$$/Piwigo/PublishDialogSections/AlbumSummary2=Album Summary", LOC "$$$/Piwigo/PublishDialogSections/NoAlbumsWithPhotos=No albums with photos found.")
								return
							end

							-- Build LrView dialog
							local dlgF = LrView.osFactory()

							-- Column widths (pixels)
							local colName = 370
							local colNum = 45
							local indentPx = 20

							-- Count leaf albums
							local albumCount = 0
							for _, node in ipairs(allNodes) do
								if node.type == "collection" then albumCount = albumCount + 1 end
							end

							local function mkRow(indent, nameStr, nameFont, pub, pubFont, mod, modFont, new, newFont)
								return dlgF:row {
									dlgF:static_text { title = "", width = indent },
									dlgF:static_text {
										title = nameStr, font = nameFont,
										width = colName - indent, truncation = 'middle',
									},
									dlgF:static_text {
										title = pub, font = pubFont or "<system>",
										width = colNum, alignment = 'right',
									},
									dlgF:static_text {
										title = mod, font = modFont or "<system>",
										width = colNum, alignment = 'right',
									},
									dlgF:static_text {
										title = new, font = newFont or "<system>",
										width = colNum, alignment = 'right',
									},
								}
							end

							-- Header
							local headerRow = mkRow(0, LOC "$$$/Piwigo/PublishDialogSections/Album=Album", "<system/bold>",
								LOC "$$$/Piwigo/PublishDialogSections/Pub=Pub.", "<system/bold>", LOC "$$$/Piwigo/PublishDialogSections/Mod=Mod.", "<system/bold>", LOC "$$$/Piwigo/PublishDialogSections/New=New", "<system/bold>")

							-- Build data rows
							local dataRows = {}
							for _, node in ipairs(allNodes) do
								local indent = node.depth * indentPx
								local modStr = node.modified > 0 and tostring(node.modified) or "-"
								local newStr = node.new > 0 and tostring(node.new) or "-"
								local modFont = node.modified > 0 and "<system/bold>" or "<system>"
								local newFont = node.new > 0 and "<system/bold>" or "<system>"

								if node.type == "set" then
									-- Parent set: separator + bold name + sub-totals in italic
									if #dataRows > 0 then
										table.insert(dataRows, dlgF:spacer { height = 6 })
									end
									table.insert(dataRows, mkRow(indent,
										node.name, "<system/bold>",
										tostring(node.published), "<system>",
										modStr, modFont,
										newStr, newFont
									))
								else
									-- Leaf album
									local hasPending = node.modified > 0 or node.new > 0
									local nameFont = hasPending and "<system/bold>" or "<system>"
									table.insert(dataRows, mkRow(indent,
										node.name, nameFont,
										tostring(node.published), "<system>",
										modStr, modFont,
										newStr, newFont
									))
								end
							end

							-- Totals row
							local totalRow = mkRow(0,
								LOC "$$$/Piwigo/PublishDialogSections/Total=TOTAL (" .. albumCount .. " " .. LOC "$$$/Piwigo/PublishDialogSections/Albums=albums)", "<system/bold>",
								tostring(totals.published), "<system/bold>",
								tostring(totals.modified), "<system/bold>",
								tostring(totals.new), "<system/bold>"
							)

							-- Assemble
							local contentItems = {
								headerRow,
								dlgF:separator { fill_horizontal = 1 },
							}
							for _, dr in ipairs(dataRows) do
								table.insert(contentItems, dr)
							end
							table.insert(contentItems, dlgF:separator { fill_horizontal = 1 })
							table.insert(contentItems, totalRow)
							contentItems.spacing = dlgF:control_spacing()

							local contents = dlgF:column(contentItems)

							local scrolled = dlgF:scrolled_view {
								width = colName + colNum * 3 + 40,
								height = math.min(500, 80 + #allNodes * 20),
								contents,
							}

							LrDialogs.presentModalDialog({
								title = LOC "$$$/Piwigo/PublishDialogSections/AlbumSummary3=Album Summary —" .. " " .. (propertyTable.LR_publish_connectionName or ""),
								contents = scrolled,
								actionVerb = "OK",
								cancelVerb = "< exclude >",
							})
						end)
					end,
				},
				f:static_text {
					title = LOC "$$$/Piwigo/PublishDialogSections/ShowSummaryAllAlbums2=Show a summary of all albums with photo counts\n(published, modified, new to publish)",
					font = "<system>",
					alignment = 'left',
					tooltip = LOC "$$$/Piwigo/PublishDialogSections/DisplaySummaryDialogListing=Display a summary dialog listing all albums and their photo status counts"
				},
			},
			f:spacer { height = 1 },

			f:row {
				f:push_button {
					title = LOC "$$$/Piwigo/PublishDialogSections/ServerInfo=Server Info\n" .. " ",
					font = "<system>",
					width = share 'buttonwidth',
					enabled = bind('Connected', propertyTable),
					tooltip = LOC "$$$/Piwigo/PublishDialogSections/ShowServerCapabilitiesVideo=Show server capabilities and video support status",
					action = function(button)
						LrTasks.startAsyncTask(function()
							local videoSupport = PiwigoAPI.getServerVideoSupport(propertyTable)
							if not videoSupport.status then
								LrDialogs.message(LOC "$$$/Piwigo/PublishDialogSections/ServerInfo2=Server Info",
									LOC "$$$/Piwigo/PublishDialogSections/CouldRetrieveServerInformation=Could not retrieve server information. Check your connection.")
								return
							end

							local dlgF = LrView.osFactory()
							local colLabel = 220
							local colValue = 350

							local function mkInfoRow(label, value, valueFont)
								return dlgF:row {
									dlgF:static_text {
										title = label,
										font = "<system/bold>",
										width = colLabel,
										alignment = 'right',
									},
									dlgF:static_text {
										title = tostring(value),
										font = valueFont or "<system>",
										width = colValue,
										alignment = 'left',
									},
								}
							end

							-- Helper: font for status display
							local function statusFont(ok)
								return ok and "<system>" or "<system/bold>"
							end

							-- Video support status
							local videoStatus
							local videoFont = "<system>"
							if videoSupport.videoJsActive then
								local name = videoSupport.videoJsName or "VideoJS"
								videoStatus = name .. " " .. LOC "$$$/Piwigo/PublishDialogSections/Active=— Active"
							elseif videoSupport.builtinPlayer then
								-- lightroom_companion >= #233 plays videos itself; VideoJS is optional
								videoStatus = LOC "$$$/Piwigo/PublishDialogSections/BuiltLightroomCompanion=Built-in (Lightroom Companion)"
							elseif videoSupport.companionRefused then
								videoStatus = LOC "$$$/Piwigo/PublishDialogSections/UnknownCompanionRefuses=Unknown (Lightroom Companion refuses this account)"
							elseif videoSupport.videoJsInstalled then
								local name = videoSupport.videoJsName or "VideoJS"
								videoStatus = name .. " " .. LOC "$$$/Piwigo/PublishDialogSections/Inactive=— INACTIVE"
								videoFont = "<system/bold>"
							else
								videoStatus = LOC "$$$/Piwigo/PublishDialogSections/Installed=Not installed"
								videoFont = "<system/bold>"
							end

							local infos = videoSupport.serverInfos
							local cfg = videoSupport.serverConfig -- may be nil if plugin not installed

							-- Section header helper
							local function mkSectionHeader(title)
								return dlgF:row {
									dlgF:static_text {
										title = title,
										font = "<system/bold>",
										width = colLabel + colValue,
									},
								}
							end

							local rows = {}

							-- ===== Piwigo Gallery =====
							table.insert(rows, mkSectionHeader(LOC "$$$/Piwigo/PublishDialogSections/PiwigoGallery=Piwigo Gallery"))
							table.insert(rows, dlgF:separator { fill_horizontal = 1 })
							table.insert(rows, mkInfoRow(LOC "$$$/Piwigo/PublishDialogSections/VersionColon=Version:", videoSupport.piwigoVersion))
							table.insert(rows, mkInfoRow(LOC "$$$/Piwigo/PublishDialogSections/PhotosColon=Photos:", infos.nb_elements or "N/A"))
							table.insert(rows, mkInfoRow(LOC "$$$/Piwigo/PublishDialogSections/AlbumsColon=Albums:", infos.nb_categories or "N/A"))
							table.insert(rows, mkInfoRow(LOC "$$$/Piwigo/PublishDialogSections/TagsColon=Tags:", infos.nb_tags or "N/A"))
							table.insert(rows, mkInfoRow(LOC "$$$/Piwigo/PublishDialogSections/UsersColon=Users:", infos.nb_users or "N/A"))
							table.insert(rows, mkInfoRow(LOC "$$$/Piwigo/PublishDialogSections/CommentsColon=Comments:", infos.nb_comments or "N/A"))

							if cfg and cfg.piwigo then
								local allTypes = cfg.piwigo.upload_form_all_types
								table.insert(rows, mkInfoRow(LOC "$$$/Piwigo/PublishDialogSections/AllFileTypesUploadColon=All file types upload:",
									allTypes and LOC "$$$/Piwigo/PublishDialogSections/Enabled=Enabled" or LOC "$$$/Piwigo/PublishDialogSections/Disabled=Disabled",
									statusFont(allTypes)))
								if cfg.piwigo.file_ext then
									local exts = table.concat(cfg.piwigo.file_ext, ", ")
									table.insert(rows, mkInfoRow(LOC "$$$/Piwigo/PublishDialogSections/AllowedExtensionsColon=Allowed extensions:", exts))
								end
							end

							table.insert(rows, dlgF:spacer { height = 6 })

							-- ===== Server & PHP =====
							if cfg then
								table.insert(rows, mkSectionHeader(LOC "$$$/Piwigo/PublishDialogSections/ServerPhp=Server && PHP"))
								table.insert(rows, dlgF:separator { fill_horizontal = 1 })

								if cfg.server then
									table.insert(rows, mkInfoRow("OS:", cfg.server.os or "N/A"))
									table.insert(rows, mkInfoRow(LOC "$$$/Piwigo/PublishDialogSections/WebServerColon=Web Server:", cfg.server.software or "N/A"))
								end

								if cfg.php then
									table.insert(rows, mkInfoRow(LOC "$$$/Piwigo/PublishDialogSections/PhpVersionColon=PHP Version:", cfg.php.version or "N/A"))
									table.insert(rows,
										mkInfoRow("upload_max_filesize:", cfg.php.upload_max_filesize or "N/A"))
									table.insert(rows, mkInfoRow("post_max_size:", cfg.php.post_max_size or "N/A"))
									table.insert(rows, mkInfoRow("memory_limit:", cfg.php.memory_limit or "N/A"))
									table.insert(rows,
										mkInfoRow("max_execution_time:", (cfg.php.max_execution_time or "N/A") .. "s"))
								end

								table.insert(rows, dlgF:spacer { height = 6 })

								-- ===== Graphics =====
								table.insert(rows, mkSectionHeader(LOC "$$$/Piwigo/PublishDialogSections/GraphicsLibraries=Graphics Libraries"))
								table.insert(rows, dlgF:separator { fill_horizontal = 1 })

								if cfg.graphics then
									if cfg.graphics.gd and type(cfg.graphics.gd) == "table" then
										table.insert(rows, mkInfoRow("GD:", cfg.graphics.gd.version or LOC "$$$/Piwigo/PublishDialogSections/Installed2=Installed"))
									else
										table.insert(rows, mkInfoRow("GD:", LOC "$$$/Piwigo/PublishDialogSections/Available=Not available", "<system/bold>"))
									end
									if cfg.graphics.imagick and type(cfg.graphics.imagick) == "table" then
										table.insert(rows,
											mkInfoRow("ImageMagick:", cfg.graphics.imagick.version or LOC "$$$/Piwigo/PublishDialogSections/Installed2=Installed"))
									else
										table.insert(rows, mkInfoRow("ImageMagick:", LOC "$$$/Piwigo/PublishDialogSections/Available=Not available"))
									end
								end

								table.insert(rows, dlgF:spacer { height = 6 })

								-- ===== Video Tools =====
								table.insert(rows, mkSectionHeader(LOC "$$$/Piwigo/PublishDialogSections/VideoMediaTools=Video && Media Tools"))
								table.insert(rows, dlgF:separator { fill_horizontal = 1 })
							end

							table.insert(rows, mkInfoRow(LOC "$$$/Piwigo/PublishDialogSections/VideoPlayerColon=Video player:", videoStatus, videoFont))

							if cfg then
								-- exec() status
								if cfg.php and cfg.php.exec_available ~= nil then
									if not cfg.php.exec_available then
										table.insert(rows, mkInfoRow("exec():", LOC "$$$/Piwigo/PublishDialogSections/Disabled2=DISABLED", "<system/bold>"))
										table.insert(rows, dlgF:row {
											dlgF:static_text { title = "", width = colLabel },
											dlgF:static_text {
												title = LOC "$$$/Piwigo/PublishDialogSections/CliToolsFfmpegExiftool=CLI tools (FFmpeg, ExifTool) cannot be detected.\nContact your hosting provider.",
												font = "<system>", width = colValue, height_in_lines = 2,
											},
										})
									end
								end

								if cfg.ffmpeg then
									local ffNotice = cfg.ffmpeg.notice
									local ffVer = cfg.ffmpeg.installed and (cfg.ffmpeg.version or LOC "$$$/Piwigo/PublishDialogSections/Installed2=Installed")
										or (ffNotice or LOC "$$$/Piwigo/PublishDialogSections/Found=Not found")
									table.insert(rows, mkInfoRow("FFmpeg:",
										ffVer, statusFont(cfg.ffmpeg.installed)))
									if not cfg.ffmpeg.installed and not cfg.ffmpeg.notice then
										table.insert(rows, dlgF:row {
											dlgF:static_text { title = "", width = colLabel },
											dlgF:static_text {
												title = LOC "$$$/Piwigo/PublishDialogSections/WithoutFfmpegVideosUpload=Without FFmpeg, videos will upload but Piwigo\nwill not generate a custom thumbnail for them.",
												font = "<system>", width = colValue, height_in_lines = 2,
											},
										})
									end
								end
								if cfg.ffprobe then
									local fpVer = cfg.ffprobe.installed and (cfg.ffprobe.version or LOC "$$$/Piwigo/PublishDialogSections/Available2=Available")
										or LOC "$$$/Piwigo/PublishDialogSections/Found=Not found"
									table.insert(rows, mkInfoRow("FFprobe:",
										fpVer, statusFont(cfg.ffprobe.installed)))
								end

								if cfg.exiftool then
									local etVer = cfg.exiftool.installed and ("v" .. (cfg.exiftool.version or "?"))
										or (cfg.exiftool.notice or LOC "$$$/Piwigo/PublishDialogSections/Found=Not found")
									table.insert(rows, mkInfoRow("ExifTool:",
										etVer, statusFont(cfg.exiftool.installed)))
								end

								if cfg.mediainfo then
									local miVer = cfg.mediainfo.installed and (cfg.mediainfo.version or LOC "$$$/Piwigo/PublishDialogSections/Installed2=Installed")
										or (cfg.mediainfo.notice or LOC "$$$/Piwigo/PublishDialogSections/Found=Not found")
									table.insert(rows, mkInfoRow("MediaInfo:",
										miVer, statusFont(cfg.mediainfo.installed)))
								end

								table.insert(rows, dlgF:spacer { height = 6 })

								-- ===== Video Readiness =====
								table.insert(rows, mkSectionHeader(LOC "$$$/Piwigo/PublishDialogSections/VideoUploadReadiness=Video Upload Readiness"))
								table.insert(rows, dlgF:separator { fill_horizontal = 1 })

								if cfg.piwigo then
									local videoReady = cfg.piwigo.video_ready
									table.insert(rows, mkInfoRow(LOC "$$$/Piwigo/PublishDialogSections/VideoUploadColon=Video upload:",
										videoReady and LOC "$$$/Piwigo/PublishDialogSections/Ready=Ready" or LOC "$$$/Piwigo/PublishDialogSections/NotConfigured=NOT CONFIGURED",
										statusFont(videoReady)))

									local allTypes = cfg.piwigo.upload_form_all_types
									table.insert(rows, mkInfoRow(LOC "$$$/Piwigo/PublishDialogSections/AllFileTypesColon=All file types:",
										allTypes and LOC "$$$/Piwigo/PublishDialogSections/Enabled=Enabled" or LOC "$$$/Piwigo/PublishDialogSections/Disabled=Disabled",
										statusFont(allTypes)))

									if cfg.piwigo.video_ext_configured then
										local vExts = cfg.piwigo.video_ext_configured
										if type(vExts) == "table" and #vExts > 0 then
											table.insert(rows, mkInfoRow(LOC "$$$/Piwigo/PublishDialogSections/VideoExtensionsColon=Video extensions:",
												table.concat(vExts, ", ")))
										else
											table.insert(rows, mkInfoRow(LOC "$$$/Piwigo/PublishDialogSections/VideoExtensionsColon=Video extensions:",
												LOC "$$$/Piwigo/PublishDialogSections/NoneConfigured=None configured", "<system/bold>"))
										end
									end

									local writable = cfg.piwigo.local_config_writable
									table.insert(rows, mkInfoRow(LOC "$$$/Piwigo/PublishDialogSections/ConfigWritableColon=Config writable:",
										writable and "Yes" or LOC "$$$/Piwigo/PublishDialogSections/NoReadOnly=No (read-only)",
										statusFont(writable)))

									-- Enable Video button if not ready: a Pro method of the Companion
									-- #80: it changes the server configuration, offered to the webmaster only
									if not videoReady and videoSupport.companionAvailable and videoSupport.companionProActive
										and propertyTable.userStatus ~= "admin" then
										table.insert(rows, dlgF:spacer { height = 6 })
										table.insert(rows, dlgF:row {
											dlgF:static_text { title = "", width = colLabel },
											dlgF:push_button {
												title = LOC "$$$/Piwigo/PublishDialogSections/EnableVideoSupport=Enable Video Support",
												width = 200,
												action = function()
													LrTasks.startAsyncTask(function()
														local result = PiwigoAPI.enableVideoSupport(propertyTable)
														if result.status == "ok" then
															LrDialogs.message(LOC "$$$/Piwigo/PublishDialogSections/VideoSupportEnabled=Video Support Enabled",
																result.message or LOC "$$$/Piwigo/PublishDialogSections/VideoSupportConfigured=Video support has been configured.",
																"info")
														elseif result.status == "already_configured" then
															LrDialogs.message(LOC "$$$/Piwigo/PublishDialogSections/VideoSupport=Video Support",
																result.message or LOC "$$$/Piwigo/PublishDialogSections/AlreadyConfigured=Already configured.",
																"info")
														else
															LrDialogs.message(LOC "$$$/Piwigo/PublishDialogSections/VideoSupportError=Video Support Error",
																result.message or LOC "$$$/Piwigo/PublishDialogSections/FailedEnableVideoSupport=Failed to enable video support.",
																"critical")
														end
													end)
												end,
											},
										})
									end
								end
							else
								-- Companion plugin not installed
								table.insert(rows, dlgF:spacer { height = 6 })
								table.insert(rows, dlgF:row {
									dlgF:static_text { title = "", width = colLabel },
									dlgF:static_text {
										title = videoSupport.companionRefused
											and LOC "$$$/Piwigo/PublishDialogSections/UpdateCompanionForAccount=Lightroom Companion is installed but does not\naccept this account: ask the webmaster to update it."
											or "",
										--title = "Install the 'PiwigoPublish Companion' plugin\non your Piwigo server for detailed diagnostics\nand automatic video configuration.",
										font = "<system>", width = colValue, height_in_lines = 3,
									},
								})
							end

							if not videoSupport.videoJsActive then
								table.insert(rows, dlgF:spacer { height = 4 })
								table.insert(rows, dlgF:row {
									dlgF:static_text { title = "", width = colLabel },
									dlgF:static_text {
										title = "",
										--title = "Install and activate the VideoJS plugin\nfrom Piwigo administration for video playback.",
										font = "<system>", width = colValue, height_in_lines = 2,
									},
								})
							end

							rows.spacing = dlgF:control_spacing()
							local contents = dlgF:column(rows)

							local scrolled = dlgF:scrolled_view {
								width = colLabel + colValue + 50,
								height = 500,
								contents,
							}

							LrDialogs.presentModalDialog({
								title = LOC "$$$/Piwigo/PublishDialogSections/ServerInfo3=Server Info —" .. " " .. (propertyTable.host or ""),
								contents = scrolled,
								actionVerb = "OK",
								cancelVerb = "< exclude >",
							})
						end)
					end,
				},
				f:static_text {
					title = LOC "$$$/Piwigo/PublishDialogSections/ShowServerCapabilitiesVideo=Show server capabilities and video support status",
					font = "<system>",
					alignment = 'left',
					tooltip = LOC "$$$/Piwigo/PublishDialogSections/DisplayServerInformationIncluding=Display server information including Piwigo version, statistics, and video plugin status"
				},
			},
			f:spacer { height = 1 },

		},


		f:spacer { height = 2 },
		-- custom metadata fields (Title and description)
		UIHelpers.createMetaDataGroupBox(f, bind),

		f:spacer { height = 2 },
		-- keyword hierarchy and synonyms, and keyword filtering
		UIHelpers.createKeywordSettingsGroupBox(f, bind),

		f:spacer { height = 2 },
		-- album custom settings and album association (one image, multiple albums)
		UIHelpers.createAlbumSettingsGroupBox(f, bind, propertyTable),

		f:spacer { height = 2 },
		-- other settings (album descriptions and comments handling)
		UIHelpers.createOtherSettingsGroupBox(f, bind, propertyTable),
		
	}
end
--
-- *************************************************
function PublishDialogSections.sectionsForTopOfDialog(f, propertyTable)
	local conDlg = connectionDialog(f, propertyTable)
	local prefDlg = prefsDialog(f, propertyTable)
	local videoDlg = vtk_ui.videoDialog(f, propertyTable)
	if not PiwigoAPI.hasCredentials(propertyTable) then
		propertyTable.Connected = false
		propertyTable.ConCheck = true
		propertyTable.ConStatus = LOC "$$$/Piwigo/PiwigoAPI/NotConnected=Not Connected"
	else

	end

	return { conDlg, prefDlg, videoDlg }
end

-- *************************************************
function PublishDialogSections.viewForCollectionSettings(f, propertyTable, info)
	return {

		title = LOC "$$$/Piwigo/PublishDialogSections/PiwigoServiceViewCollection=Piwigo Service View for Collection Settings",
		bind_to_object = propertyTable,
		f:row {
			f:static_text {
				title = LOC "$$$/Piwigo/PublishDialogSections/EntirePiwigoPublishService=For entire Piwigo-LRC-Publish-Service",
				alignment = 'left',
				fill_horizontal = 1,
			},
		},
	}
end

-- *************************************************
function PublishDialogSections.sectionsForBottomOfDialog(f, propertyTable)
	return {}
end
